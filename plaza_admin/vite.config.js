import { defineConfig } from 'vite';
import preact from '@preact/preset-vite';
if (process.argv.includes('build') && !process.env.VITE_SUPABASE_ANON_KEY) throw new Error('VITE_SUPABASE_ANON_KEY is not set');
// Everything with a hash in its name goes in /admin/a/, which browsers keep for good (see vercel.json)
export default defineConfig({ base: '/admin/', plugins: [preact()], build: { assetsDir: 'a', target: 'es2022', assetsInlineLimit: 0 } });
