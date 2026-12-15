const mongoose = require('mongoose');

const nonNegativeNumber = {
  type: Number,
  min: [0, 'Value cannot be negative'],
};

const deliverySchema = new mongoose.Schema({
  batchNo: { type: String, required: true, unique: true, trim: true },
  sku: { type: String, required: true, trim: true },
  productName: { type: String, required: true, trim: true },
  productType: { type: String, required: true, enum: ['HDD', 'SSD'] },
  supplier: { type: String, required: true, trim: true },
  qty: { type: Number, required: true, min: [1, 'Quantity must be greater than 0'] },
  badSectorCount: { ...nonNegativeNumber, default: 0 },
  thermalPeakC: { ...nonNegativeNumber, default: 0 },
  throttleEvents: { ...nonNegativeNumber, default: 0 },
  status: {
    type: String,
    enum: ['pending', 'passed', 'quarantined', 'released'],
    default: 'pending',
  },
  failReasons: { type: [String], default: [] },
  reviewNote: { type: String, default: '' },
  defectType: { type: String, default: '' },
  photoUrl: { type: String, default: '' },
  notes: { type: String, default: '' },
  releasedAt: { type: Date, default: null },
}, { timestamps: true });

const inventorySchema = new mongoose.Schema({
  itemCode: { type: String, required: true, unique: true, trim: true },
  itemName: { type: String, required: true, trim: true },
  location: { type: String, required: true, trim: true },
  stockQty: { ...nonNegativeNumber, default: 0 },
  reorderLevel: { ...nonNegativeNumber, default: 0 },
}, { timestamps: true });

const productionSchema = new mongoose.Schema({
  machineId: { type: String, required: true, trim: true },
  shift: { type: String, required: true, enum: ['A', 'B', 'C'] },
  unitsProduced: { ...nonNegativeNumber, default: 0 },
  unitsDefective: { ...nonNegativeNumber, default: 0 },
  defectType: { type: String, default: '' },
}, { timestamps: true });

const userSchema = new mongoose.Schema({
  username: { type: String, required: true, unique: true, trim: true, lowercase: true },
  passwordHash: { type: String, required: true },
  role: {
    type: String,
    required: true,
    enum: ['manager', 'qa', 'warehouse'],
  },
  employeeId: { type: String, default: '' },
}, { timestamps: true });

module.exports = {
  Delivery: mongoose.model('Delivery', deliverySchema),
  Inventory: mongoose.model('Inventory', inventorySchema),
  Production: mongoose.model('Production', productionSchema),
  User: mongoose.model('User', userSchema),
};
