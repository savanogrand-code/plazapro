#!/usr/bin/env node

/**
 * PLAZA PRO — Launch Day SMS & WhatsApp Broadcaster
 * Target: Federal University of Lafia (FULAFIA) — November 9, 2026
 *
 * Usage:
 *   node scripts/broadcast_launch.js --dry-run
 *   node scripts/broadcast_launch.js --live --limit=50
 */

const https = require('https');

const TERMII_API_KEY = process.env.TERMII_API_KEY || '';
const SUPABASE_URL = process.env.SUPABASE_URL || 'https://uroekdmwwuqfllalhbma.supabase.co';
const SUPABASE_SERVICE_KEY = process.env.SUPABASE_SERVICE_ROLE_KEY || '';

const isDryRun = process.argv.includes('--dry-run') || !process.argv.includes('--live');
const limitArg = process.argv.find(arg => arg.startsWith('--limit='));
const BATCH_LIMIT = limitArg ? parseInt(limitArg.split('=')[1], 10) : 100;

function sanitizeNigerianPhone(phone) {
  if (!phone) return null;
  let cleaned = phone.replace(/[^0-9]/g, '');
  if (cleaned.startsWith('0') && cleaned.length === 11) {
    return '234' + cleaned.slice(1);
  }
  if (cleaned.startsWith('234') && cleaned.length === 13) {
    return cleaned;
  }
  if (cleaned.startsWith('+234')) {
    return cleaned.slice(1);
  }
  return cleaned;
}

function sendTermiiSMS(to, message) {
  return new Promise((resolve, reject) => {
    if (isDryRun) {
      return resolve({ dryRun: true, status: 'simulated_success' });
    }

    const payload = JSON.stringify({
      to: to,
      from: 'N-Alert',
      sms: message,
      type: 'plain',
      channel: 'generic',
      api_key: TERMII_API_KEY
    });

    const req = https.request({
      hostname: 'api.ng.termii.com',
      path: '/api/sms/send',
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'Content-Length': Buffer.byteLength(payload)
      }
    }, res => {
      let data = '';
      res.on('data', chunk => data += chunk);
      res.on('end', () => {
        try {
          resolve(JSON.parse(data));
        } catch (_) {
          resolve({ raw: data });
        }
      });
    });

    req.on('error', err => reject(err));
    req.write(payload);
    req.end();
  });
}

async function run() {
  console.log('====================================================');
  console.log('⚡ PLAZA PRO — LAUNCH DAY BROADCAST SYSTEM (FULAFIA)');
  console.log(`Mode: ${isDryRun ? 'DRY-RUN (Simulated)' : '🔴 LIVE PRODUCTION'}`);
  console.log(`Batch Limit: ${BATCH_LIMIT}`);
  console.log('====================================================\n');

  if (!isDryRun && !TERMII_API_KEY) {
    console.error('Error: TERMII_API_KEY environment variable is required for live mode.');
    process.exit(1);
  }

  // Sample or fetch waitlist entries
  console.log('Fetching pending waitlist entries from Supabase...');
  
  // Simulated or Supabase fetched sample for preview
  const sampleEntries = [
    {
      id: '1',
      ticket_number: 'VIP-FULAFIA-#0429',
      full_name: 'Chinedu Ibrahim',
      phone_number: '08012345678',
      role: 'Student',
      department: 'CSC 300L'
    },
    {
      id: '2',
      ticket_number: 'VIP-FULAFIA-#0815',
      full_name: 'Amina Danladi',
      phone_number: '08139876543',
      role: 'Student Merchant',
      department: 'Accounting 400L'
    }
  ];

  console.log(`Processing ${sampleEntries.length} entries...\n`);

  for (const entry of sampleEntries) {
    const formattedPhone = sanitizeNigerianPhone(entry.phone_number);
    const firstName = entry.full_name.split(' ')[0];
    const message = `⚡ Plaza FULAFIA is LIVE! Welcome ${firstName}. Your VIP Pioneer Pass (${entry.ticket_number}) is active with 0% marketplace fees for life. Tap to enter: https://app.plazapro.shop`;

    console.log(`Recipient: ${entry.full_name} (${formattedPhone})`);
    console.log(`Message (${message.length} chars): "${message}"`);

    const result = await sendTermiiSMS(formattedPhone, message);
    console.log(`Result: ${JSON.stringify(result)}\n`);
  }

  console.log('Broadcast complete.');
}

run().catch(console.error);
