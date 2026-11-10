-- ==============================================================================
-- PLAZA SUPER-APP — 04: FULAFIA CAMPUS SEED DATA
-- Description: Baseline Campus Definition, Verified Academic Past Questions,
--              Campus Kitchens & Dining Menus, and Sample Verified Lodges.
-- Run Order: 4 of 4 (or run 00_COMPLETE_ALL_IN_ONE.sql)
-- Target: Supabase / PostgreSQL 15+
-- ==============================================================================

-- ==============================================================================
-- 1. SEED CAMPUSES
-- ==============================================================================
INSERT INTO public.campuses (id, name, code, short_name, state, city, is_active)
VALUES
  ('fulafia', 'Federal University of Lafia', 'FULAFIA', 'FULAFIA', 'Nasarawa', 'Lafia', true),
  ('unilag', 'University of Lagos', 'UNILAG', 'UNILAG', 'Lagos', 'Akoka', false),
  ('futo', 'Federal University of Technology Owerri', 'FUTO', 'FUTO', 'Imo', 'Owerri', false)
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name,
  code = EXCLUDED.code,
  short_name = EXCLUDED.short_name,
  is_active = EXCLUDED.is_active;

-- ==============================================================================
-- 2. SEED VERIFIED ACADEMIC PAST QUESTIONS & REVISION PACKS
-- ==============================================================================
INSERT INTO public.academic_materials (
  id,
  course_code,
  course_title,
  faculty,
  department,
  campus_id,
  level,
  material_type,
  file_url,
  file_format,
  file_size,
  session_year,
  semester,
  uploader_name,
  uploader_role,
  download_count,
  upvote_count,
  description,
  has_watermark,
  is_verified,
  created_at
) VALUES
(
  'a1111111-0001-4000-8000-000000000001',
  'GST 111',
  'Philosophy, Logic and Human Existence',
  'Arts & Humanities',
  'General Studies Division',
  'fulafia',
  '100 Level',
  'pastQuestion',
  'https://images.unsplash.com/photo-1544716278-ca5e3f4abd8c?auto=format&fit=crop&w=800&q=80',
  'PDF',
  '1.4 MB',
  '2023/2024',
  'First Semester',
  'Plaza Academic Team',
  'Admin',
  142,
  38,
  'Official FULAFIA Past Questions for GST 111 (Philosophy, Logic and Human Existence). Covers deductive reasoning, informal fallacies, African philosophy, and logic symbols with verified review notes.',
  true,
  true,
  NOW() - INTERVAL '5 days'
),
(
  'a1111111-0002-4000-8000-000000000002',
  'GST 112',
  'Communication in English I',
  'Arts & Humanities',
  'General Studies Division',
  'fulafia',
  '100 Level',
  'pastQuestion',
  'https://images.unsplash.com/photo-1456513080510-7bf3a84b82f8?auto=format&fit=crop&w=800&q=80',
  'PDF',
  '2.1 MB',
  '2023/2024',
  'First Semester',
  'Faculty Course Rep',
  'Course Rep',
  210,
  64,
  'Comprehensive 5-Year Past Questions Compilation with Model Answers for GST 112. Includes Concord, Lexis & Structure, Essay Writing mechanics, and Common Grammatical Pitfalls for exams.',
  true,
  true,
  NOW() - INTERVAL '4 days'
),
(
  'a1111111-0003-4000-8000-000000000003',
  'MTH 111',
  'General Mathematics I (Algebra & Trigonometry)',
  'Science',
  'Mathematics',
  'fulafia',
  '100 Level',
  'pastQuestion',
  'https://images.unsplash.com/photo-1509228468518-180dd4864904?auto=format&fit=crop&w=800&q=80',
  'PDF',
  '3.8 MB',
  '2023/2024',
  'First Semester',
  'NAMS Academic Board',
  'Admin',
  315,
  89,
  'Step-by-step solved Past Questions for MTH 111. Covers Quadratic Equations, Mathematical Induction, Binomial Theorem, Matrices & Determinants, Partial Fractions, and De Moivre''s Theorem.',
  true,
  true,
  NOW() - INTERVAL '3 days'
),
(
  'a1111111-0004-4000-8000-000000000004',
  'CHM 111',
  'General Chemistry I (Physical & Inorganic)',
  'Science',
  'Chemistry',
  'fulafia',
  '100 Level',
  'pastQuestion',
  'https://images.unsplash.com/photo-1532094349884-543bc11b234d?auto=format&fit=crop&w=800&q=80',
  'PDF',
  '2.9 MB',
  '2023/2024',
  'First Semester',
  'FACS Academic Unit',
  'Course Rep',
  188,
  45,
  'Past examination question bank for CHM 111: Stoichiometry, Gas Laws, Atomic Structure, Periodic Trends, Chemical Bonding, and Thermodynamics with clear equation derivations.',
  true,
  true,
  NOW() - INTERVAL '2 days'
),
(
  'a1111111-0005-4000-8000-000000000005',
  'PHY 111',
  'General Physics I (Mechanics & Properties of Matter)',
  'Science',
  'Physics',
  'fulafia',
  '100 Level',
  'pastQuestion',
  'https://images.unsplash.com/photo-1636466497217-26a8cbeaf0aa?auto=format&fit=crop&w=800&q=80',
  'PDF',
  '4.2 MB',
  '2023/2024',
  'First Semester',
  'Physics Dept Rep',
  'Course Rep',
  240,
  71,
  'Standard solved exam questions on Vectors, Linear & Circular Motion, Gravitation, Work, Energy & Power, Elasticity, Surface Tension, and Fluid Dynamics.',
  true,
  true,
  NOW() - INTERVAL '1 day'
),
(
  'a1111111-0006-4000-8000-000000000006',
  'GST 113',
  'Nigerian Peoples and Culture',
  'Social Sciences',
  'General Studies Division',
  'fulafia',
  '100 Level',
  'summaryNotes',
  'https://images.unsplash.com/photo-1497633762265-9d179a990aa6?auto=format&fit=crop&w=800&q=80',
  'PDF',
  '1.8 MB',
  '2023/2024',
  'First Semester',
  'Student Union Academic Desk',
  'Admin',
  175,
  52,
  'High-yield revision notes and objective exam practice questions covering the pre-colonial history, ethnic configurations, traditional institutions, and socio-cultural evolution of Nigeria.',
  true,
  true,
  NOW()
)
ON CONFLICT (id) DO UPDATE SET
  course_code = EXCLUDED.course_code,
  course_title = EXCLUDED.course_title,
  file_url = EXCLUDED.file_url,
  is_verified = EXCLUDED.is_verified;

-- ==============================================================================
-- 3. SEED CAMPUS DINING, KITCHENS & FOOD MENUS
-- ==============================================================================
INSERT INTO public.kitchen_chefs (
  id,
  name,
  kitchen_name,
  lodge_name,
  avatar_url,
  phone_number,
  whatsapp_number,
  rating,
  reviews_count,
  delivery_time,
  delivery_fee,
  is_open_now,
  is_open,
  specialty,
  bio,
  campus_id,
  created_at
) VALUES
(
  'c1a00001-0000-4000-b000-000000000001',
  'Mama Put Gandu',
  'Mama Put Gandu',
  'Gandu Junction',
  'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=400&q=80',
  '08031234567',
  '08031234567',
  4.9,
  86,
  '15-25 mins',
  250,
  true,
  true,
  'Swallow, Soups & Jollof',
  'Fresh, hot home-cooked meals delivered across all Gandu student lodges. Generous student portions guaranteed.',
  'fulafia',
  NOW()
),
(
  'c1a00001-0000-4000-b000-000000000002',
  'Campus Bites & Grills',
  'Campus Bites & Grills',
  'Behind College of Medicine',
  'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=400&q=80',
  '08059876543',
  '08059876543',
  4.7,
  54,
  '20-30 mins',
  300,
  true,
  true,
  'Sharwama, Grills & Fast Bites',
  'Crispy chicken, beef shawarma, grilled fish, seasoned fries and chilled fresh fruit smoothies.',
  'fulafia',
  NOW()
),
(
  'c1a00001-0000-4000-b000-000000000003',
  'Royal Treat Catering',
  'Royal Treat Catering',
  'Maraba Akunza',
  'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=400&q=80',
  '08123456789',
  '08123456789',
  4.8,
  42,
  '20-35 mins',
  300,
  true,
  true,
  'Fried Rice, Pasta & Chicken',
  'Smoky party jollof rice, special fried rice, spicy stir-fry spaghetti, and peppered chicken wings.',
  'fulafia',
  NOW()
)
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name,
  rating = EXCLUDED.rating,
  is_open_now = EXCLUDED.is_open_now;

-- Seed Food Menu Items
INSERT INTO public.food_items (
  id,
  kitchen_id,
  vendor_id,
  name,
  title,
  kitchen_name,
  lodge_location,
  description,
  price,
  photo_url,
  category,
  is_available,
  prep_time,
  created_at
) VALUES
(
  'f1a00001-0000-4000-c000-000000000001',
  'c1a00001-0000-4000-b000-000000000001',
  'c1a00001-0000-4000-b000-000000000001',
  'Smoky Jollof Rice & Fried Chicken',
  'Smoky Jollof Rice & Fried Chicken',
  'Mama Put Gandu',
  'Gandu Junction',
  'Signature party-style firewood jollof rice served with fried plantain (dodo) and seasoned chicken quarter.',
  1800,
  'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?auto=format&fit=crop&w=800&q=80',
  'rice',
  true,
  '15 mins',
  NOW()
),
(
  'f1a00001-0000-4000-c000-000000000002',
  'c1a00001-0000-4000-b000-000000000001',
  'c1a00001-0000-4000-b000-000000000001',
  'Pounded Yam & Rich Egusi Soup',
  'Pounded Yam & Rich Egusi Soup',
  'Mama Put Gandu',
  'Gandu Junction',
  'Steaming smooth pounded yam served with thick egusi soup, stockfish, cow leg, and tender beef.',
  2200,
  'https://images.unsplash.com/photo-1512058564366-18510be2db19?auto=format&fit=crop&w=800&q=80',
  'swallow',
  true,
  '20 mins',
  NOW()
),
(
  'f1a00001-0000-4000-c000-000000000003',
  'c1a00001-0000-4000-b000-000000000002',
  'c1a00001-0000-4000-b000-000000000002',
  'Double Sausage Chicken Shawarma',
  'Double Sausage Chicken Shawarma',
  'Campus Bites & Grills',
  'Behind College of Medicine',
  'Juicy grilled shredded chicken wrapped with two frankfurter sausages, fresh cabbage, and spicy cream.',
  2000,
  'https://images.unsplash.com/photo-1555939594-58d7cb561ad1?auto=format&fit=crop&w=800&q=80',
  'fast_food',
  true,
  '10 mins',
  NOW()
),
(
  'f1a00001-0000-4000-c000-000000000004',
  'c1a00001-0000-4000-b000-000000000003',
  'c1a00001-0000-4000-b000-000000000003',
  'Special Fried Rice & Peppered Turkey',
  'Special Fried Rice & Peppered Turkey',
  'Royal Treat Catering',
  'Maraba Akunza',
  'Sweet corn and green pea seasoned fried rice served with coleslaw and a crispy peppered turkey wing.',
  2500,
  'https://images.unsplash.com/photo-1565299624946-b28f40a0ae38?auto=format&fit=crop&w=800&q=80',
  'rice',
  true,
  '20 mins',
  NOW()
)
ON CONFLICT (id) DO UPDATE SET
  name = EXCLUDED.name,
  price = EXCLUDED.price,
  is_available = EXCLUDED.is_available;

-- ==============================================================================
-- 4. SEED SAMPLE VERIFIED LODGES (ATTACHED SAFELY TO FIRST ADMIN/USER)
-- ==============================================================================
DO $$
DECLARE
  v_landlord_id UUID;
BEGIN
  -- Find an existing user or admin to own the sample lodges
  SELECT id INTO v_landlord_id
  FROM public.profiles
  ORDER BY created_at ASC
  LIMIT 1;

  -- Only seed sample lodges if at least one profile exists in the database
  IF v_landlord_id IS NOT NULL THEN
    INSERT INTO public.listings (
      id, owner_id, user_id, title, description, category, lodge_name, room_type,
      rent_amount, rent_period, address, location, latitude, longitude,
      amenities, house_rules, no_sudden_increment, is_available, is_verified, is_featured,
      campus_id, status, created_at, updated_at
    ) VALUES
    (
      'e1a00001-0000-4000-a000-000000000001',
      v_landlord_id,
      v_landlord_id,
      'Crown Villa Executive Self-Contain',
      'Newly finished executive self-contain in the heart of Gandu Student Village. Features personal prepaid meter, constant borehole water with overhead tanks, fully tiled floors, private kitchenette, and secured perimeter fencing with gate security guard.',
      'self_contained',
      'Crown Villa',
      'Self-Contain',
      160000,
      'yearly',
      'Gandu Student Village, Near Transformer',
      'Gandu Village',
      8.5015,
      8.5182,
      ARRAY['Borehole Water', 'Prepaid Meter', 'Security Guard', 'Tiled Floor', 'Ensuite Bathroom', 'Fenced Compound'],
      'Gate closes at 10:30 PM. No loud noise after 11 PM. Clean your corridor section.',
      true,
      true,
      true,
      true,
      'fulafia',
      'active',
      NOW(),
      NOW()
    ),
    (
      'e1a00001-0000-4000-a000-000000000002',
      v_landlord_id,
      v_landlord_id,
      'Al-Haqq Student Residence',
      'Spacious self-contain room in a calm, serene study environment behind Gandu Central Mosque. Well-aerated room with ceiling fan, running tap water, clean soakaway, and personal bathroom. Close to campus walking paths.',
      'self_contained',
      'Al-Haqq Residence',
      'Self-Contain',
      140000,
      'yearly',
      'Behind Gandu Central Mosque, Gandu',
      'Gandu Central',
      8.5008,
      8.5175,
      ARRAY['Borehole Water', 'Tiled Floor', 'Ceiling Fan', 'Ensuite Bathroom', 'Well Ventilated'],
      'Peaceful study environment. Respect neighboring tenants.',
      true,
      true,
      true,
      false,
      'fulafia',
      'active',
      NOW(),
      NOW()
    ),
    (
      'e1a00001-0000-4000-a000-000000000003',
      v_landlord_id,
      v_landlord_id,
      'Peace Lodge Single Room',
      'Affordable, well-maintained single room in Maraba Akunza. Less than 7 minutes walking distance to FULAFIA Permanent Site gate. Water running 24/7 with a backup generator for pumping.',
      'single_room',
      'Peace Lodge',
      'Single Room',
      90000,
      'yearly',
      'Maraba Akunza, Near Campus Gate',
      'Maraba Akunza',
      8.4980,
      8.5150,
      ARRAY['24/7 Water', 'Backup Pumping Generator', 'Paved Yard', 'Close to Campus Gate'],
      'Payment receipts issued immediately. No subletting without approval.',
      true,
      true,
      true,
      true,
      'fulafia',
      'active',
      NOW(),
      NOW()
    )
    ON CONFLICT (id) DO UPDATE SET
      title = EXCLUDED.title,
      rent_amount = EXCLUDED.rent_amount,
      is_available = EXCLUDED.is_available;
  END IF;
END $$;
