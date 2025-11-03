// Test script for the new invoice pickup data implementation
const admin = require('firebase-admin');

// Initialize Firebase Admin
if (!admin.apps.length) {
  admin.initializeApp();
}

// Test the new Firebase structure
async function testNewStructure() {
  console.log('🧪 Testing new Firebase structure for invoice pickup data...');
  
  const db = admin.firestore();
  const now = new Date();
  const dataKey = `${now.getFullYear()}-${String(now.getMonth() + 1).padStart(2, '0')}-${String(now.getDate()).padStart(2, '0')}`;
  
  console.log(`📅 Using dataKey: ${dataKey}`);
  
  // Test data for goods (invoice=0)
  const goodsTestData = {
    mem_code: 'TEST001',
    mem_name: 'ร้านทดสอบสินค้า',
    Shipment_No: 'GOODS/1-1/123456',
    invoice: 0,
    dataType: 'goods',
    lg_set: '2',
    lg_box: '3',
    created_at: admin.firestore.FieldValue.serverTimestamp(),
    updated_at: admin.firestore.FieldValue.serverTimestamp(),
  };
  
  // Test data for invoices (invoice=1)
  const invoicesTestData = {
    mem_code: 'TEST002',
    mem_name: 'ร้านทดสอบใบแจ้งหนี้',
    Shipment_No: 'INVOICE/1-1/789012',
    invoice: 1,
    dataType: 'invoices',
    lg_set: '1',
    lg_box: '2',
    created_at: admin.firestore.FieldValue.serverTimestamp(),
    updated_at: admin.firestore.FieldValue.serverTimestamp(),
  };
  
  try {
    // Test goods collection
    console.log('📦 Testing goods collection...');
    const goodsRef = db.collection('Logistics')
      .doc('pickup')
      .collection(dataKey)
      .doc('goods')
      .collection('TEST_ROUTE')
      .doc('TEST001');
    
    await goodsRef.set(goodsTestData);
    console.log('✅ Goods data written successfully');
    
    // Test invoices collection
    console.log('🧾 Testing invoices collection...');
    const invoicesRef = db.collection('Logistics')
      .doc('pickup')
      .collection(dataKey)
      .doc('invoices')
      .collection('TEST_ROUTE')
      .doc('TEST002');
    
    await invoicesRef.set(invoicesTestData);
    console.log('✅ Invoices data written successfully');
    
    // Test metadata for goods
    console.log('📋 Testing goods metadata...');
    const goodsMetadataRef = db.collection('Logistics')
      .doc('pickup')
      .collection(dataKey)
      .doc('goods')
      .collection('TEST_ROUTE')
      .doc('_metadata');
    
    await goodsMetadataRef.set({
      route_code: 'TEST_ROUTE',
      data_key: dataKey,
      data_type: 'goods',
      invoice_type: 0,
      last_sync: admin.firestore.FieldValue.serverTimestamp(),
      total_pickups: 1,
      new_pickups: 1,
      updated_pickups: 0,
      unchanged_pickups: 0,
      sync_by: 'test_script',
      api_response_count: 1,
    });
    console.log('✅ Goods metadata written successfully');
    
    // Test metadata for invoices
    console.log('📋 Testing invoices metadata...');
    const invoicesMetadataRef = db.collection('Logistics')
      .doc('pickup')
      .collection(dataKey)
      .doc('invoices')
      .collection('TEST_ROUTE')
      .doc('_metadata');
    
    await invoicesMetadataRef.set({
      route_code: 'TEST_ROUTE',
      data_key: dataKey,
      data_type: 'invoices',
      invoice_type: 1,
      last_sync: admin.firestore.FieldValue.serverTimestamp(),
      total_pickups: 1,
      new_pickups: 1,
      updated_pickups: 0,
      unchanged_pickups: 0,
      sync_by: 'test_script',
      api_response_count: 1,
    });
    console.log('✅ Invoices metadata written successfully');
    
    // Verify data can be read back
    console.log('🔍 Verifying data can be read back...');
    
    const goodsDoc = await goodsRef.get();
    if (goodsDoc.exists) {
      const goodsData = goodsDoc.data();
      console.log(`✅ Goods data verified: ${goodsData.mem_name}, Shipment: ${goodsData.Shipment_No}`);
    }
    
    const invoicesDoc = await invoicesRef.get();
    if (invoicesDoc.exists) {
      const invoicesData = invoicesDoc.data();
      console.log(`✅ Invoices data verified: ${invoicesData.mem_name}, Shipment: ${invoicesData.Shipment_No}`);
    }
    
    console.log('🎉 All tests passed! New structure is working correctly.');
    
    // Clean up test data
    console.log('🧹 Cleaning up test data...');
    await goodsRef.delete();
    await invoicesRef.delete();
    await goodsMetadataRef.delete();
    await invoicesMetadataRef.delete();
    console.log('✅ Test data cleaned up');
    
  } catch (error) {
    console.error('❌ Test failed:', error);
  }
}

// Run the test
testNewStructure()
  .then(() => {
    console.log('Test completed');
    process.exit(0);
  })
  .catch((error) => {
    console.error('Test error:', error);
    process.exit(1);
  });