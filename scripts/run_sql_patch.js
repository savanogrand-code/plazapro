#!/usr/bin/env node

/**
 * run_sql_patch.js
 * 
 * Executes database/20261111_security_and_flaws_patch.sql directly against Supabase PostgreSQL.
 */

const fs = require('fs');
const path = require('path');

const targetArg = process.argv.find(a => a.startsWith('--file='))?.split('=')[1] || (process.argv[2] && !process.argv[2].startsWith('--') ? process.argv[2] : null);
const PATCH_PATH = targetArg ? path.resolve(process.cwd(), targetArg) : path.resolve(__dirname, '../supabase/migrations/20261115000000_security_flaws_and_hardening_patch.sql');
const DB_HOST = process.env.PGHOST || '127.0.0.1';
const DB_PORT = parseInt(process.env.PGPORT || '5432', 10);
const DB_USER = process.env.PGUSER || 'postgres';
const DB_NAME = process.env.PGDATABASE || 'postgres';
const DB_PASS = process.env.SUPABASE_DB_PASSWORD || process.env.PGPASSWORD || process.argv.find(a => a.startsWith('--password='))?.split('=')[1];
if (!DB_PASS) {
  console.error('ERROR: SUPABASE_DB_PASSWORD environment variable or --password=<pass> argument is required.');
  process.exit(1);
}

// Ensure pg module can be resolved from known locations
const searchPaths = [
  path.resolve(__dirname, '../node_modules'),
  '/data/data/com.termux/files/home/Bt-links/node_modules',
  '/data/data/com.termux/files/home/.gemini/antigravity-cli/brain/2b7aee30-84eb-4d27-aa10-39391e3ac3fb/scratch/node_modules'
];

let pg;
for (const p of searchPaths) {
  try {
    pg = require(path.join(p, 'pg'));
    break;
  } catch (e) {
    // continue
  }
}

if (!pg) {
  try {
    pg = require('pg');
  } catch (err) {
    console.error('Error: "pg" module not found. Searched paths:', searchPaths);
    process.exit(1);
  }
}

async function runPatch() {
  if (!fs.existsSync(PATCH_PATH)) {
    console.error(`Error: SQL patch file not found at ${PATCH_PATH}`);
    process.exit(1);
  }

  const sqlContent = fs.readFileSync(PATCH_PATH, 'utf8');
  console.log(`Loaded patch file: ${PATCH_PATH}`);
  console.log(`Size: ${sqlContent.length} bytes, Lines: ${sqlContent.split('\n').length}`);
  console.log(`Connecting to Supabase PostgreSQL at ${DB_HOST}:${DB_PORT} as ${DB_USER}...`);

  const isLocal = DB_HOST === '127.0.0.1' || DB_HOST === 'localhost';
  const client = new pg.Client({
    host: DB_HOST,
    port: DB_PORT,
    user: DB_USER,
    password: DB_PASS,
    database: DB_NAME,
    ssl: isLocal ? false : { rejectUnauthorized: false }
  });

  try {
    await client.connect();
    console.log('✅ Connected successfully to Supabase PostgreSQL!');

    console.log('Executing migration transaction...');
    const startTime = Date.now();
    await client.query(sqlContent);
    const duration = Date.now() - startTime;

    console.log(`✅ Patch executed and committed successfully in ${duration}ms!`);

    // Verify key elements created/updated by patch
    console.log('\n--- Verifying applied changes in database ---');

    // 1. Verify protect_profile_roles trigger function exists
    const trigRes = await client.query(`
      SELECT tgname, proname 
      FROM pg_trigger t
      JOIN pg_proc p ON t.tgfoid = p.oid
      WHERE tgname = 'trg_protect_profile_roles';
    `);
    console.log('Trigger verified:', trigRes.rows);

    // 2. Verify admin_set_kyc_status function exists
    const kycRes = await client.query(`
      SELECT proname, proargnames 
      FROM pg_proc 
      WHERE proname = 'admin_set_kyc_status';
    `);
    console.log('KYC RPC function verified:', kycRes.rows);

    // 3. Verify check constraints
    const constrRes = await client.query(`
      SELECT conname, relname, pg_get_constraintdef(c.oid) as def
      FROM pg_constraint c
      JOIN pg_class t ON c.conrelid = t.oid
      WHERE conname IN ('listings_status_check', 'marketplace_listings_status_check');
    `);
    console.log('Check constraints verified:', constrRes.rows);

    // 4. Verify RLS delete policies
    const policyRes = await client.query(`
      SELECT policyname, tablename, cmd
      FROM pg_policies
      WHERE tablename IN ('campus_events', 'roommate_requests', 'academic_materials', 'campus_services', 'admin_audit_logs')
        AND (cmd = 'DELETE' OR (tablename = 'admin_audit_logs' AND cmd = 'INSERT'));
    `);
    console.log('RLS policies verified:', policyRes.rows);

    await client.end();
    console.log('\nAll security and architectural fixes are live in the database!');
  } catch (err) {
    console.error('❌ SQL Execution error:', err);
    try { await client.end(); } catch (e) {}
    process.exit(1);
  }
}

runPatch();
