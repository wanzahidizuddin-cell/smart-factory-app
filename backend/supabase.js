const { createClient } = require('@supabase/supabase-js');

function createSupabaseClient() {
  if (!process.env.SUPABASE_URL || !process.env.SUPABASE_SERVICE_KEY) {
    throw new Error('SUPABASE_URL and SUPABASE_SERVICE_KEY are required');
  }

  return createClient(
    process.env.SUPABASE_URL,
    process.env.SUPABASE_SERVICE_KEY,
    { auth: { persistSession: false } },
  );
}

function toDeliveryRow(document) {
  const value = document.toObject ? document.toObject() : document;
  return {
    mongo_id: String(value._id),
    batch_no: value.batchNo,
    sku: value.sku,
    product_name: value.productName,
    product_type: value.productType,
    supplier: value.supplier,
    qty: value.qty,
    bad_sector_count: value.badSectorCount,
    thermal_peak_c: value.thermalPeakC,
    throttle_events: value.throttleEvents,
    status: value.status,
    fail_reasons: Array.isArray(value.failReasons)
      ? value.failReasons.join('; ')
      : String(value.failReasons || ''),
    review_note: value.reviewNote,
  };
}

function toInventoryRow(document) {
  const value = document.toObject ? document.toObject() : document;
  return {
    mongo_id: String(value._id),
    sku: value.itemCode,
    name: value.itemName,
    rack_location: value.location,
    current_quantity: value.stockQty,
    reorder_level: value.reorderLevel,
  };
}

function toProductionRow(document) {
  const value = document.toObject ? document.toObject() : document;
  return {
    mongo_id: String(value._id),
    machine_id: value.machineId,
    shift: value.shift,
    units_produced: value.unitsProduced,
    units_defective: value.unitsDefective,
    defect_type: value.defectType,
  };
}

async function uploadPhoto(file) {
  if (!file) return null;
  const supabase = createSupabaseClient();
  const bucket = process.env.SUPABASE_BUCKET || 'defect-photos';
  const extension = (file.originalname || 'photo.jpg').split('.').pop();
  const objectName = `inspections/${Date.now()}-${Math.random().toString(36).slice(2)}.${extension}`;
  const { error } = await supabase.storage
    .from(bucket)
    .upload(objectName, file.buffer, {
      contentType: file.mimetype,
      upsert: false,
    });
  if (error) throw error;
  const { data } = supabase.storage.from(bucket).getPublicUrl(objectName);
  return data.publicUrl;
}

async function syncDelivery(document) {
  const supabase = createSupabaseClient();
  const { error } = await supabase
    .from('deliveries')
    .upsert(toDeliveryRow(document), { onConflict: 'mongo_id' });
  if (error) throw error;
}

async function syncInventory(document) {
  const supabase = createSupabaseClient();
  const { error } = await supabase
    .from('inventory_items')
    .upsert(toInventoryRow(document), { onConflict: 'mongo_id' });
  if (error) throw error;
}

async function syncProduction(document) {
  const supabase = createSupabaseClient();
  const { error } = await supabase
    .from('production')
    .upsert(toProductionRow(document), { onConflict: 'mongo_id' });
  if (error) throw error;
}

async function syncPending({ Delivery, Inventory, Production }) {
  const [deliveries, inventory, production] = await Promise.all([
    Delivery.find({}),
    Inventory.find({}),
    Production.find({}),
  ]);

  for (const delivery of deliveries) await syncDelivery(delivery);
  for (const item of inventory) await syncInventory(item);
  for (const record of production) await syncProduction(record);
  return {
    deliveries: deliveries.length,
    inventory: inventory.length,
    production: production.length,
  };
}

module.exports = {
  createSupabaseClient,
  uploadPhoto,
  syncDelivery,
  syncInventory,
  syncProduction,
  syncPending,
  toDeliveryRow,
  toInventoryRow,
  toProductionRow,
};
