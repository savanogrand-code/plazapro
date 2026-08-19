-- Add latitude and longitude columns to listings (housing)
ALTER TABLE listings 
  ADD COLUMN IF NOT EXISTS latitude DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS longitude DOUBLE PRECISION;

-- Add latitude and longitude columns to marketplace_listings
ALTER TABLE marketplace_listings 
  ADD COLUMN IF NOT EXISTS latitude DOUBLE PRECISION,
  ADD COLUMN IF NOT EXISTS longitude DOUBLE PRECISION;

-- Set FULAFIA campus center as default for existing listings without coordinates
UPDATE listings 
  SET latitude = 8.4966 + (random() * 0.01 - 0.005),
      longitude = 8.5156 + (random() * 0.01 - 0.005)
  WHERE latitude IS NULL;

UPDATE marketplace_listings 
  SET latitude = 8.4966 + (random() * 0.01 - 0.005),
      longitude = 8.5156 + (random() * 0.01 - 0.005)
  WHERE latitude IS NULL;

NOTIFY pgrst, 'reload schema';
