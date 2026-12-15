require('dotenv').config();

const mongoose = require('mongoose');
const { Delivery, Inventory, Production } = require('./models');
const { syncPending } = require('./supabase');

async function run() {
  const mongoUri = process.env.MONGODB_URI || process.env.MONGO_URI;
  if (!mongoUri) throw new Error('MONGODB_URI or MONGO_URI is required');
  await mongoose.connect(mongoUri);

  await Promise.all([
    Delivery.deleteMany({ batchNo: /^DLV-800/ }),
    Inventory.deleteMany({ itemCode: /^WD-(BLU|SSD)/ }),
    Production.deleteMany({ machineId: /Assembly Line|Burn-in Chamber|Thermal Test Rig/ }),
  ]);

  await Delivery.create([
    {
      batchNo: 'DLV-8001',
      sku: 'WD-BLU-1TB-001',
      productName: 'WD Blue 1TB Internal HDD',
      productType: 'HDD',
      supplier: 'Assembly Plant A',
      qty: 300,
      badSectorCount: 0,
      thermalPeakC: 0,
      throttleEvents: 0,
      status: 'passed',
      failReasons: [],
    },
    {
      batchNo: 'DLV-8002',
      sku: 'WD-SSD-1TB-002',
      productName: 'WD SSD 1TB NVMe',
      productType: 'SSD',
      supplier: 'Assembly Plant B',
      qty: 200,
      badSectorCount: 0,
      thermalPeakC: 84,
      throttleEvents: 7,
      status: 'quarantined',
      failReasons: [
        'Thermal peak exceeded 70C',
        'Thermal throttling detected',
      ],
    },
    {
      batchNo: 'DLV-8003',
      sku: 'WD-BLU-2TB-003',
      productName: 'WD Blue 2TB Internal HDD',
      productType: 'HDD',
      supplier: 'Assembly Plant A',
      qty: 150,
      badSectorCount: 0,
      thermalPeakC: 0,
      throttleEvents: 0,
      status: 'pending',
      failReasons: [],
    },
  ]);

  await Inventory.create([
    {
      itemCode: 'WD-BLU-1TB-001',
      itemName: 'WD Blue 1TB Internal HDD',
      location: 'Warehouse A, Rack 12',
      stockQty: 850,
      reorderLevel: 200,
    },
    {
      itemCode: 'WD-SSD-1TB-002',
      itemName: 'WD SSD 1TB NVMe',
      location: 'Warehouse B, Rack 5',
      stockQty: 45,
      reorderLevel: 150,
    },
  ]);

  await Production.create([
    { machineId: 'Assembly Line 1', shift: 'A', unitsProduced: 480, unitsDefective: 3, defectType: 'Connector misalignment' },
    { machineId: 'Assembly Line 2', shift: 'B', unitsProduced: 520, unitsDefective: 2, defectType: 'Label mismatch' },
    { machineId: 'Burn-in Chamber 1', shift: 'A', unitsProduced: 360, unitsDefective: 4, defectType: 'Thermal instability' },
    { machineId: 'Thermal Test Rig 1', shift: 'C', unitsProduced: 240, unitsDefective: 1, defectType: 'Overtemperature' },
  ]);

  const synced = await syncPending({ Delivery, Inventory, Production });
  console.log(JSON.stringify({ seeded: true, synced }, null, 2));
  await mongoose.disconnect();
}

run().catch((error) => {
  console.error(error);
  process.exit(1);
});
