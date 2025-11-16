const { query } = require('./db/db');

async function testSchema() {
  try {
    console.log('Testing MySQL schema...');

    // Test 1: Check tables
    const tables = await query('SHOW TABLES');
    console.log('Tables created:', tables.map(t => Object.values(t)[0]));

    // Test 2: Check row counts
    const tableNames = ['users', 'levels', 'sections', 'slots', 'bookings', 'payments', 'transactions', 'navigation_paths', 'vehicle_types', 'wallets'];
    for (const table of tableNames) {
      const count = await query(`SELECT COUNT(*) as count FROM ${table}`);
      console.log(`${table}: ${count[0].count} rows`);
    }

    // Test 3: Check triggers
    const triggers = await query('SHOW TRIGGERS');
    console.log('Triggers:', triggers.map(t => t.Trigger));

    // Test 4: Sample queries
    const levels = await query('SELECT * FROM levels');
    console.log('Levels:', levels);

    const availableSlots = await query('SELECT COUNT(*) as count FROM slots WHERE status = ?', ['AVAILABLE']);
    console.log('Available slots:', availableSlots[0].count);

    console.log('✅ Schema validation successful!');
  } catch (error) {
    console.error('❌ Schema validation failed:', error.message);
  }
}

testSchema();
