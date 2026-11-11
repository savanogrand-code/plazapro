#!/usr/bin/env node

/**
 * run_sql_patch.js
 * 
 * Executes database/20261111_security_and_flaws_patch.sql against Supabase.
 * Supports:
 *   1) Supabase Management Access Token (sbp_...): via POST https://api.supabase.com/v1/projects/:ref/database/query
 *   2) Supabase Database Password: via pg client to db.<ref>.supabase.co:5432
 */

const fs = require('fs');
const path = require('path');
const https = require('https');

const PROJECT_REF = 'uroekdmwwuqfllalhbma';
const PATCH_PATH = path.resolve(__dirname, '../database/20261111_security_and_flaws_patch.sql');

async function main() {
  if (!fs.existsSync(PATCH_PATH)) {
    console.error(`Error: SQL patch file not found at ${PATCH_PATH}`);
    process.exit(1);
  }

  const sqlContent = fs.readFileSync(PATCH_PATH, 'utf8');
  console.log(`Loaded SQL patch (${sqlContent.length} bytes, ${sqlContent.split('\n').length} lines).`);

  const sbpToken = process.env.SUPABASE_ACCESS_TOKEN || process.argv.find(a => a.startsWith('--token='))?.split('=')[1];
  const dbPassword = process.env.SUPABASE_DB_PASSWORD || process.argv.find(a => a.startsWith('--password='))?.split('=')[1];

  if (sbpToken) {
    console.log(`Attempting execution via Supabase Management API for project: ${PROJECT_REF}...`);
    try {
      const result = await executeViaManagementApi(PROJECT_REF, sbpToken, sqlContent);
      console.log('SQL Migration executed successfully via Supabase Management API!');
      console.log('Result:', result);
      process.exit(0);
    } catch (err) {
      console.error('Management API execution failed:', err.message);
      process.exit(1);
    }
  }

  if (dbPassword) {
    console.log(`Attempting execution via PostgreSQL TCP direct connection to db.${PROJECT_REF}.supabase.co:5432...`);
    try {
      await executeViaPostgres(PROJECT_REF, dbPassword, sqlContent);
      console.log('SQL Migration executed successfully via PostgreSQL TCP connection!');
      process.exit(0);
    } catch (err) {
      console.error('PostgreSQL direct execution failed:', err.message);
      process.exit(1);
    }
  }

  console.log(`
================================================================================
PLAZA SUPABASE SQL RUNNER
================================================================================
To execute the SQL migration patch directly from this terminal, choose one:

Option A: Provide your Supabase Access Token (sbp_...)
  node scripts/run_sql_patch.js --token=sbp_xxxxxxxxxxxxxxxxxxxx

Option B: Provide your Supabase Database Password
  node scripts/run_sql_patch.js --password=your_db_password

Option C: Run directly in Supabase Dashboard (Fastest & Zero Setup)
  1. Open: https://supabase.com/dashboard/project/${PROJECT_REF}/sql/new
  2. Copy and paste the contents of:
     database/20261111_security_and_flaws_patch.sql
  3. Click "Run".
================================================================================
`);
}

function executeViaManagementApi(projectRef, token, query) {
  return new Promise((resolve, reject) => {
    const postData = JSON.stringify({ query });
    const req = https.request({
      hostname: 'api.supabase.com',
      port: 443,
      path: `/v1/projects/${projectRef}/database/query`,
      method: 'POST',
      headers: {
        'Authorization': `Bearer ${token}`,
        'Content-Type': 'application/json',
        'Content-Length': Buffer.byteLength(postData)
      }
    }, (res) => {
      let body = '';
      res.on('data', chunk => body += chunk);
      res.on('end', () => {
        if (res.statusCode >= 200 && res.statusCode < 300) {
          try {
            resolve(JSON.parse(body));
          } catch {
            resolve(body);
          }
        } else {
          reject(new Error(`HTTP ${res.statusCode}: ${body}`));
        }
      });
    });

    req.on('error', reject);
    req.write(postData);
    req.end();
  });
}

async function executeViaPostgres(projectRef, password, query) {
  let pg;
  try {
    pg = require('pg');
  } catch {
    console.log('Installing pg package in local dependencies...');
    const { execSync } = require('child_process');
    execSync('npm install --no-save pg', { stdio: 'inherit' });
    pg = require('pg');
  }

  const client = new pg.Client({
    host: `aws-0-eu-central-1.pooler.supabase.com`,
    port: 6543,
    user: `postgres.${projectRef}`,
    password: password,
    database: 'postgres',
    ssl: { rejectUnauthorized: false }
  });

  await client.connect();
  console.log('Connected to PostgreSQL successfully. Executing migration script...');
  await client.query(query);
  await client.end();
}

main().catch(err => {
  console.error('Fatal error:', err);
  process.exit(1);
});
