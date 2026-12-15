const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const multer = require('multer');
const { Delivery, Inventory, Production, User } = require('./models');
const {
  syncDelivery,
  syncInventory,
  syncProduction,
  syncPending,
  uploadPhoto,
  createSupabaseClient,
} = require('./supabase');

const router = express.Router();
const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: 10 * 1024 * 1024 },
});

function requireJwt(req, res, next) {
  const authorization = req.headers.authorization || '';
  const token = authorization.startsWith('Bearer ') ? authorization.slice(7) : null;
  if (!token) return res.status(401).json({ error: 'Unauthorized' });
  try {
    req.user = jwt.verify(token, process.env.JWT_SECRET);
    return next();
  } catch {
    return res.status(401).json({ error: 'Invalid or expired token' });
  }
}

function requireAdminKey(req, res, next) {
  if (req.headers['x-admin-key'] !== process.env.ADMIN_KEY) {
    return res.status(403).json({ error: 'Forbidden' });
  }
  return next();
}

function requireNodeRedKey(req, res, next) {
  if (req.headers['x-api-key'] !== process.env.NODERED_API_KEY) {
    return res.status(403).json({ error: 'Forbidden' });
  }
  return next();
}

function qualityGate(delivery, body) {
  const badSectorCount = Number(body.badSectorCount ?? delivery.badSectorCount ?? 0);
  const thermalPeakC = Number(body.thermalPeakC ?? delivery.thermalPeakC ?? 0);
  const throttleEvents = Number(body.throttleEvents ?? delivery.throttleEvents ?? 0);
  const hasResults = body.result !== undefined
    || body.status !== undefined
    || badSectorCount > 0
    || thermalPeakC > 0
    || throttleEvents > 0;

  let status = body.result ?? body.status;
  if (!hasResults) {
    status = 'pending';
  } else if (delivery.productType === 'HDD' && badSectorCount > 0) {
    status = 'quarantined';
  } else if (
    delivery.productType === 'SSD'
    && (thermalPeakC > 70 || throttleEvents > 0)
  ) {
    status = 'quarantined';
  } else if (!status) {
    status = 'passed';
  }

  if (!['passed', 'quarantined', 'pending'].includes(status)) {
    throw new Error('result must be passed, quarantined, or pending');
  }

  const failReasons = [];
  if (status === 'quarantined') {
    if (delivery.productType === 'HDD' && badSectorCount > 0) {
      failReasons.push('Bad sector count greater than 0');
    }
    if (delivery.productType === 'SSD' && thermalPeakC > 70) {
      failReasons.push('Thermal peak exceeded 70C');
    }
    if (delivery.productType === 'SSD' && throttleEvents > 0) {
      failReasons.push('Thermal throttling detected');
    }
  }

  return {
    badSectorCount,
    thermalPeakC,
    throttleEvents,
    status,
    failReasons,
  };
}

router.get(['/','/health'], (_req, res) => {
  res.json({ ok: true, service: 'smart-factory-api' });
});

router.post('/api/auth/register', requireAdminKey, async (req, res, next) => {
  try {
    const { username, password, role = 'warehouse', employeeId = '' } = req.body;
    if (!username || !password) {
      return res.status(400).json({ error: 'username and password are required' });
    }
    const normalizedUsername = username.trim().toLowerCase();
    const passwordHash = await bcrypt.hash(password, 12);
    const userCount = await User.countDocuments();
    const allowedRoles = ['manager', 'qa', 'warehouse'];
    if (!allowedRoles.includes(role)) {
      return res.status(400).json({ error: 'Invalid role' });
    }
    const user = await User.create({
      username: normalizedUsername,
      passwordHash,
      role: userCount === 0 ? 'manager' : role,
      employeeId,
    });
    return res.status(201).json({
      id: user.id,
      username: user.username,
      role: user.role,
      employeeId: user.employeeId,
    });
  } catch (error) {
    return next(error);
  }
});

router.post('/api/auth/login', async (req, res, next) => {
  try {
    const { username, password } = req.body;
    const user = await User.findOne({
      username: String(username || '').trim().toLowerCase(),
    });
    if (!user || !(await bcrypt.compare(password || '', user.passwordHash))) {
      return res.status(401).json({ error: 'Invalid credentials' });
    }
    const token = jwt.sign(
      { sub: user.id, username: user.username, role: user.role },
      process.env.JWT_SECRET,
      { expiresIn: '12h' },
    );
    return res.json({
      token,
      user: {
        id: user.id,
        username: user.username,
        role: user.role,
        employeeId: user.employeeId,
      },
    });
  } catch (error) {
    return next(error);
  }
});

router.get('/api/deliveries', requireJwt, async (req, res, next) => {
  try {
    const filter = req.query.status ? { status: req.query.status } : {};
    const deliveries = await Delivery.find(filter).sort({ createdAt: -1 });
    return res.json(deliveries);
  } catch (error) {
    return next(error);
  }
});

router.post('/api/deliveries', requireJwt, async (req, res, next) => {
  try {
    const deliveryDraft = new Delivery(req.body);
    const gate = qualityGate(deliveryDraft, req.body);
    const delivery = await Delivery.create({
      ...req.body,
      ...gate,
    });
    await syncDelivery(delivery);
    return res.status(201).json(delivery);
  } catch (error) {
    return next(error);
  }
});

router.patch('/api/deliveries/:id/qc', requireJwt, upload.single('photo'), async (req, res, next) => {
  try {
    const delivery = await Delivery.findById(req.params.id);
    if (!delivery) return res.status(404).json({ error: 'Delivery not found' });

    let photoUrl = req.body.photoUrl || delivery.photoUrl || '';
    if (req.file) photoUrl = await uploadPhoto(req.file);
    const gate = qualityGate(delivery, req.body);
    delivery.set({
      ...gate,
      defectType: req.body.defectType || delivery.defectType,
      photoUrl,
      notes: req.body.notes ?? delivery.notes,
    });

    router.patch('/api/deliveries/by-batch/:batchNo/qc', requireJwt, upload.single('photo'), async (req, res, next) => {
      try {
        const delivery = await Delivery.findOne({ batchNo: req.params.batchNo });
        if (!delivery) return res.status(404).json({ error: 'Delivery not found' });

        let photoUrl = req.body.photoUrl || delivery.photoUrl || '';
        if (req.file) photoUrl = await uploadPhoto(req.file);
        const gate = qualityGate(delivery, req.body);
        delivery.set({
          ...gate,
          defectType: req.body.defectType || delivery.defectType,
          photoUrl,
          notes: req.body.notes ?? delivery.notes,
        });
        await delivery.save();
        await syncDelivery(delivery);
        return res.json(delivery);
      } catch (error) {
        return next(error);
      }
    });
    await delivery.save();
    await syncDelivery(delivery);
    return res.json(delivery);
  } catch (error) {
    return next(error);
  }
});

router.patch('/api/deliveries/:id/release', requireJwt, async (req, res, next) => {
  try {
    const delivery = await Delivery.findById(req.params.id);
    if (!delivery) return res.status(404).json({ error: 'Delivery not found' });
    delivery.status = 'released';
    delivery.reviewNote = req.body.reviewNote || req.body.releaseNote || delivery.reviewNote;
    delivery.releasedAt = new Date();
    await delivery.save();
    await syncDelivery(delivery);
    return res.json(delivery);
  } catch (error) {
    return next(error);
  }
});

router.patch('/api/deliveries/by-batch/:batchNo/release', requireJwt, async (req, res, next) => {
  try {
    const delivery = await Delivery.findOne({ batchNo: req.params.batchNo });
    if (!delivery) return res.status(404).json({ error: 'Delivery not found' });
    delivery.status = 'released';
    delivery.reviewNote = req.body.reviewNote || req.body.releaseNote || delivery.reviewNote;
    delivery.releasedAt = new Date();
    await delivery.save();
    await syncDelivery(delivery);
    return res.json(delivery);
  } catch (error) {
    return next(error);
  }
});

router.get('/api/inventory', requireJwt, async (_req, res, next) => {
  try {
    return res.json(await Inventory.find({}).sort({ itemCode: 1 }));
  } catch (error) {
    return next(error);
  }
});

router.post('/api/inventory', requireJwt, async (req, res, next) => {
  try {
    const item = await Inventory.create(req.body);
    await syncInventory(item);
    return res.status(201).json(item);
  } catch (error) {
    return next(error);
  }
});

router.get('/api/production', requireJwt, async (_req, res, next) => {
  try {
    return res.json(await Production.find({}).sort({ createdAt: -1 }));
  } catch (error) {
    return next(error);
  }
});

router.post('/api/production', requireJwt, async (req, res, next) => {
  try {
    const record = await Production.create(req.body);
    await syncProduction(record);
    return res.status(201).json(record);
  } catch (error) {
    return next(error);
  }
});

router.get('/api/dashboard/summary', requireJwt, async (_req, res, next) => {
  try {
    const [pending, passed, quarantined, inventory] = await Promise.all([
      Delivery.countDocuments({ status: 'pending' }),
      Delivery.countDocuments({ status: 'passed' }),
      Delivery.countDocuments({ status: 'quarantined' }),
      Inventory.find({
        $expr: { $lte: ['$stockQty', '$reorderLevel'] },
      }).countDocuments(),
    ]);
    return res.json({
      pending,
      passed,
      quarantined,
      lowStock: inventory,
    });
  } catch (error) {
    return next(error);
  }
});

router.get('/api/vendor-scorecard', requireJwt, async (_req, res, next) => {
  try {
    const completed = await Delivery.find({ status: { $ne: 'pending' } });
    const bySupplier = new Map();
    for (const delivery of completed) {
      const entry = bySupplier.get(delivery.supplier) || { supplier: delivery.supplier, total: 0, passed: 0, quarantined: 0 };
      entry.total += 1;
      if (delivery.status === 'passed') entry.passed += 1;
      if (delivery.status === 'quarantined') entry.quarantined += 1;
      bySupplier.set(delivery.supplier, entry);
    }
    return res.json(Array.from(bySupplier.values()));
  } catch (error) {
    return next(error);
  }
});

router.get('/api/trace/:value', requireJwt, async (req, res, next) => {
  try {
    const delivery = await Delivery.findOne({ batchNo: req.params.value });
    if (!delivery) return res.status(404).json({ error: 'Trace record not found' });
    return res.json(delivery);
  } catch (error) {
    return next(error);
  }
});

router.post('/api/sync/pending', requireJwt, async (_req, res, next) => {
  try {
    return res.json(await syncPending({ Delivery, Inventory, Production }));
  } catch (error) {
    return next(error);
  }
});

router.post('/api/node-red/deliveries', requireNodeRedKey, async (req, res, next) => {
  try {
    const deliveryDraft = new Delivery(req.body);
    const gate = qualityGate(deliveryDraft, req.body);
    const delivery = await Delivery.create({
      ...req.body,
      ...gate,
    });
    await syncDelivery(delivery);
    return res.status(201).json(delivery);
  } catch (error) {
    return next(error);
  }
});

router.post('/api/node-red/inventory', requireNodeRedKey, async (req, res, next) => {
  try {
    const item = await Inventory.create(req.body);
    await syncInventory(item);
    return res.status(201).json(item);
  } catch (error) {
    return next(error);
  }
});

router.post('/api/node-red/production', requireNodeRedKey, async (req, res, next) => {
  try {
    const record = await Production.create(req.body);
    await syncProduction(record);
    return res.status(201).json(record);
  } catch (error) {
    return next(error);
  }
});

async function uploadPhotoRoute(req, res, next) {
  try {
    return res.json({ photoUrl: await uploadPhoto(req.file) });
  } catch (error) {
    return next(error);
  }
}

router.post('/api/sync/upload-photo', requireJwt, upload.single('photo'), uploadPhotoRoute);
router.post('/api/upload', requireJwt, upload.single('photo'), uploadPhotoRoute);

router.use((error, _req, res, _next) => {
  if (error.name === 'ValidationError') {
    return res.status(400).json({ error: error.message });
  }
  if (error.code === 11000) {
    return res.status(409).json({ error: 'Duplicate record' });
  }
  return res.status(500).json({ error: error.message || 'Internal server error' });
});

module.exports = router;
