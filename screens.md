# Plaza App Screen Blueprint

This defines the complete Plaza experience from authentication through every major user and admin screen. It should become the written source of truth before generating more visual comps or changing code.

## 1. Authentication and Onboarding

### 1. Splash Screen

**Purpose:** Establish Plaza branding while the app checks authentication and profile state.

**Content:**
- Plaza logo
- “Your campus. One super-app.”
- Warm cream background
- Small loading indicator
- Optional “Powered by BT-LINKS CYBER VENTURES” legal line

**States:**
- Loading authentication
- Loading user profile
- Redirecting to Home
- Redirecting to Welcome
- Redirecting to Role Selection

---

### 2. Welcome Screen

**Purpose:** Introduce Plaza to new users.

**Content:**
- Hero illustration or campus lifestyle image
- Headline: “Everything around your campus”
- Supporting text covering housing, marketplace, food, events, study, and services
- Primary button: “Create account”
- Secondary button: “Sign in”
- Legal links: Privacy Policy and Terms of Service

---

### 3. Sign In Screen

**Purpose:** Allow existing users to access their account.

**Content:**
- Plaza logo
- Heading: “Welcome back”
- Email field
- Password field
- Password visibility toggle
- “Forgot password?” link
- Primary button: “Sign in”
- Divider: “or continue with”
- Google/social authentication option
- Link to Sign Up

**States:**
- Empty form
- Invalid email
- Incorrect password
- Loading
- Network error
- Successful login

---

### 4. Sign Up Screen

**Purpose:** Create a new Plaza account.

**Content:**
- Full name field
- Email field
- Phone number field
- Password field
- Confirm password field
- Terms acceptance checkbox
- Primary button: “Create account”
- Link back to Sign In

**States:**
- Password strength feedback
- Validation errors
- Loading
- Email already registered
- Successful registration

---

### 5. Role Selection Screen

**Purpose:** Identify how the user will use Plaza.

**Options:**
- Student
- Landlord or Property Manager
- Seller
- Service Provider
- Food Vendor
- Event Organizer

**Content:**
- Large selectable role cards
- Short description for each role
- Primary button: “Continue”
- Ability to change role later through profile settings

---

### 6. Verification Screen

**Purpose:** Verify the user and build trust across Plaza.

**Content:**
- Verification progress indicator
- Student ID upload
- School selection
- NIN or identity verification where required
- Profile photo
- Verification explanation
- Primary button: “Submit verification”

**States:**
- Not started
- Documents selected
- Uploading
- Under review
- Verified
- Rejected with reason
- Resubmit documents

---

### 7. Suspended Account Screen

**Purpose:** Explain why account access is restricted.

**Content:**
- Clear account status message
- Reason for suspension
- Restriction date, where applicable
- “Contact support” button
- “Appeal decision” button
- Sign-out option

---

# 2. Main App Shell

The main app should use one consistent shell:

- Warm cream background
- Compact top app bar
- Bottom navigation
- Amber primary actions
- Rounded cards
- Editorial serif headings
- Modern sans-serif UI text
- Consistent spacing and iconography

## Primary Navigation

Recommended main navigation:

1. Home
2. Chats
3. Saved
4. Profile

The center action should be a prominent amber “Post” button that opens the Create Menu.

---

# 3. Home Experience

### 8. Home Dashboard

**Purpose:** Give users a personalized overview of campus activity.

**Content:**
- Greeting: “Good morning, David”
- Profile avatar
- Weather and campus information
- Search field
- Campus announcement banner
- Quick-access categories:
  - Housing
  - Marketplace
  - Food
  - Events
  - Study
  - Services
  - Roommates
  - Map
- Featured hostels
- Trending marketplace products
- Campus kitchens
- Upcoming events
- Study materials
- Recommended services

**Actions:**
- Search Plaza
- Open category
- Save listing
- Chat seller or host
- View all content in a category

---

### 9. Search Screen

**Purpose:** Search across all Plaza services.

**Content:**
- Search input
- Recent searches
- Suggested searches
- Filter chips:
  - All
  - Housing
  - Marketplace
  - Food
  - Events
  - Study
  - Services
  - Roommates
- Search result cards
- Sort and filter controls

**States:**
- Empty search
- Loading
- Results
- No results
- Network error

---

### 10. Campus Map Screen

**Purpose:** Help users find hostels, services, food vendors, and campus locations.

**Content:**
- Interactive map
- User location
- Category filter chips
- Map markers
- Nearby results drawer
- Location detail preview
- Directions button

**Categories:**
- Hostels
- Food
- Services
- Events
- Campus buildings
- Shops
- Transport points

---

# 4. Housing

### 11. Housing Listings Screen

**Purpose:** Help students discover verified accommodation.

**Content:**
- Header: “Housing”
- Search and filter buttons
- Tabs:
  - All
  - Hostels
  - Apartments
  - Rooms
  - Shared spaces
- Listing cards with:
  - Property image
  - Verified badge
  - Price
  - Location
  - Room type
  - Amenities
  - Availability
  - Save button

**Primary action:** “List a place”

---

### 12. Housing Listing Detail Screen

**Purpose:** Show complete information about a property.

**Content:**
- Image gallery
- Verified property badge
- Property name
- Price and payment period
- Location
- Distance from campus
- Amenities
- Availability
- Description
- House rules
- Safety information
- Host profile
- Reviews or verification details
- Map preview

**Actions:**
- Save listing
- Share listing
- Chat host
- Contact host
- Report listing

**Sticky bottom action:**
- “Chat host”
- “Contact host”

---

### 13. Create Housing Listing Screen

**Purpose:** Allow landlords and verified users to list accommodation.

**Steps:**
1. Property type
2. Location
3. Price
4. Availability
5. Photos and videos
6. Amenities
7. Description
8. Contact preferences
9. Preview
10. Submit for review

**States:**
- Draft
- Uploading images
- Awaiting approval
- Published
- Rejected with correction request

---

# 5. Marketplace

### 14. Marketplace Screen

**Purpose:** Let students buy and sell items around campus.

**Content:**
- Search bar
- Category chips:
  - All
  - Electronics
  - Textbooks
  - Fashion
  - Furniture
  - Appliances
  - Services
- Featured products
- Nearby products
- Product cards with:
  - Image
  - Price
  - Title
  - Seller
  - Location
  - Verification status
  - Save button

**Primary action:** “Sell an item”

---

### 15. Marketplace Product Detail Screen

**Purpose:** Display complete item information.

**Content:**
- Product image gallery
- Product title
- Price
- Condition
- Description
- Seller profile
- Seller verification
- Location
- Date posted
- Similar listings

**Actions:**
- Chat seller
- Save item
- Share
- Report listing

---

### 16. Create Marketplace Listing Screen

**Purpose:** Allow users to sell a product.

**Steps:**
1. Upload photos
2. Product title
3. Category
4. Price
5. Condition
6. Description
7. Location
8. Preview
9. Publish

**States:**
- Draft
- Uploading
- Published
- Sold
- Paused
- Rejected

---

# 6. Food

### 17. Food Screen

**Purpose:** Help students find meals and campus kitchens.

**Content:**
- Search food
- Open kitchens
- Food categories:
  - Rice
  - Snacks
  - Drinks
  - Breakfast
  - Local meals
- Kitchen cards
- Meal cards
- Delivery or pickup time
- Open/closed status
- Cart indicator

---

### 18. Kitchen Detail Screen

**Purpose:** Show a food vendor’s menu and information.

**Content:**
- Kitchen cover image
- Kitchen name
- Rating
- Open/closed status
- Delivery time
- Menu categories
- Food item cards
- Prices
- Add-to-cart buttons
- Vendor information

---

### 19. Food Cart Screen

**Purpose:** Review and submit a food order.

**Content:**
- Selected items
- Quantity controls
- Remove item action
- Vendor information
- Delivery or pickup option
- Delivery location
- Order subtotal
- Service fee
- Total amount
- Checkout button

**States:**
- Empty cart
- Active cart
- Restaurant closed
- Item unavailable
- Order submitted

---

# 7. Events

### 20. Events Screen

**Purpose:** Discover campus events and activities.

**Content:**
- Featured event
- Event categories:
  - Academic
  - Social
  - Sports
  - Religious
  - Career
  - Entertainment
- Upcoming event cards
- Date and time
- Venue
- Organizer
- Ticket status

---

### 21. Event Detail Screen

**Purpose:** Provide complete event information.

**Content:**
- Event cover image
- Event title
- Date and time
- Venue
- Organizer profile
- Description
- Event rules
- Ticket pricing
- Available ticket count
- Attendee information

**Actions:**
- Get ticket
- Share event
- Save event
- Contact organizer

---

### 22. Create Event Screen

**Purpose:** Allow organizers to publish events.

**Steps:**
1. Event image
2. Event title
3. Category
4. Date and time
5. Venue
6. Description
7. Ticket type and price
8. Capacity
9. Preview
10. Publish

---

### 23. My Tickets Screen

**Purpose:** Display purchased event tickets.

**Content:**
- Upcoming tickets
- Past tickets
- QR ticket code
- Event details
- Ticket status
- Add to wallet/share option

---

### 24. My Hosted Events Screen

**Purpose:** Help organizers manage their events.

**Content:**
- Published events
- Draft events
- Past events
- Ticket sales
- Attendee count
- Event status

---

### 25. Manage Event Screen

**Purpose:** Manage one hosted event.

**Content:**
- Event performance summary
- Ticket sales
- Attendee list
- QR check-in
- Edit event
- Send announcement
- Cancel event
- Export attendee data

---

# 8. Study and Academics

### 26. Academics Screen

**Purpose:** Create a shared study materials library.

**Content:**
- Search materials
- Department filters
- Course filters
- Material types:
  - Past questions
  - Lecture notes
  - Slides
  - Handouts
  - Textbooks
- Popular materials
- Recently uploaded materials
- Saved materials

---

### 27. Upload Material Screen

**Purpose:** Allow students to contribute academic resources.

**Content:**
- File picker
- Course code
- Course title
- Level
- Material type
- Academic session
- Description
- Upload button

**States:**
- File selected
- Uploading
- Processing
- Published
- Pending moderation
- Rejected

---

### 28. Material Detail Screen

**Purpose:** Show information about one academic resource.

**Content:**
- File title
- Course
- Material type
- Uploaded by
- Upload date
- Page count
- Download count
- Description
- Related resources

**Actions:**
- Open material
- Download
- Save
- Report

---

### 29. Material Reader Screen

**Purpose:** Read an academic document inside Plaza.

**Content:**
- Document viewer
- Page navigation
- Search within document
- Zoom controls
- Bookmark
- Night reading mode
- Download/share action

---

# 9. Services

### 30. Services Screen

**Purpose:** Connect students with campus service providers.

**Categories:**
- Graphics design
- Photography
- Hair and beauty
- Laundry
- Repairs
- Transport
- Tutoring
- Printing
- Cleaning
- Tech support

**Content:**
- Search field
- Category filters
- Service provider cards
- Ratings
- Price range
- Location
- Availability

---

### 31. Service Detail Screen

**Purpose:** Explain one service provider’s offer.

**Content:**
- Provider image
- Name and verification
- Service description
- Portfolio
- Pricing
- Reviews
- Availability
- Location

**Actions:**
- Chat provider
- Request service
- Save provider
- Report provider

---

### 32. Create Service Screen

**Purpose:** Allow users to advertise a service.

**Content:**
- Service title
- Category
- Images or portfolio
- Description
- Pricing
- Availability
- Location
- Contact preferences
- Publish button

---

# 10. Roommates

### 33. Roommates Screen

**Purpose:** Help students find compatible roommates.

**Content:**
- Roommate request cards
- Preferred location
- Budget
- Gender preference, where applicable
- Year or level
- Lifestyle preferences
- Verification status
- Match score

**Filters:**
- Location
- Budget
- Gender
- Year
- Lifestyle
- Move-in date

---

### 34. Create Roommate Request Screen

**Purpose:** Allow a student to describe their roommate needs.

**Content:**
- Preferred location
- Budget
- Move-in date
- Room type
- Lifestyle preferences
- Short bio
- Contact preference
- Publish request

---

### 35. Roommate Detail Screen

**Purpose:** Show a roommate request in detail.

**Content:**
- User profile
- Verification status
- Preferred accommodation
- Budget
- Lifestyle details
- Move-in timeline
- About the student

**Actions:**
- Chat
- Save request
- Report request
- Send interest

---

### 36. My Roommate Requests Screen

**Purpose:** Manage the user’s roommate activity.

**Content:**
- Active requests
- Pending interests
- Accepted matches
- Closed requests
- Edit request
- Pause request
- Delete request

---

# 11. Create and Posting

### 37. Create Menu Screen

**Purpose:** Give users one clear starting point for posting content.

**Options:**
- List a home
- Sell an item
- Offer a service
- Create an event
- Upload study material
- Create roommate request

**Design:**
- Rounded bottom sheet
- Large icon tiles
- Short descriptions
- Clear close action
- Amber primary accent

---

# 12. Chat

### 38. Chat Inbox Screen

**Purpose:** Display all Plaza conversations.

**Content:**
- Search chats
- All chats
- Marketplace chats
- Housing chats
- Service chats
- Plaza support chat
- Conversation rows
- Unread counts
- Online indicators
- Last message previews

---

### 39. Chat Detail Screen

**Purpose:** Allow users to communicate safely.

**Content:**
- Conversation header
- Verification status
- Message history
- Text input
- Image attachment
- Report/block options
- Listing preview inside chat
- Safety reminder

**States:**
- Empty conversation
- Sending
- Sent
- Failed
- Blocked user
- Report submitted

---

# 13. Saved Content

### 40. Saved Screen

**Purpose:** Store listings, materials, events, and services for later.

**Tabs:**
- All
- Housing
- Marketplace
- Food
- Events
- Study
- Services
- Roommates

**Content:**
- Saved item cards
- Search saved items
- Move item to collection
- Remove saved item

---

### 41. Collection Detail Screen

**Purpose:** Organize saved items into custom groups.

**Content:**
- Collection title
- Collection description
- Saved content grid/list
- Add item
- Rename collection
- Delete collection
- Share collection

---

# 14. Profile and Account

### 42. Profile Screen

**Purpose:** Present the user’s public identity and activity.

**Content:**
- Profile photo
- Full name
- Verification badge
- School
- Bio
- Listings count
- Saved count
- Reviews
- Recent listings
- Recent activity

**Actions:**
- Edit profile
- View public profile
- Open settings
- View own listings

---

### 43. Edit Profile Screen

**Purpose:** Update personal information.

**Fields:**
- Profile photo
- Full name
- Username
- Phone number
- School
- Department
- Level
- Bio
- Location

---

### 44. Settings Screen

**Purpose:** Manage account and application preferences.

**Sections:**
- Account information
- Verification
- Notifications
- Appearance
- Privacy
- Security
- Blocked users
- Help and support
- Terms of Service
- Privacy Policy
- About Plaza

**Legal footer:**

> Plaza  
> A product of BT-LINKS CYBER VENTURES  
> RC / BN: 8626419  
> TIN: 33363106-0001

---

### 45. My Listings Screen

**Purpose:** Manage the user’s published content.

**Tabs:**
- Active
- Pending
- Sold
- Archived
- Rejected

**Content:**
- Listing cards
- Edit
- Pause
- Mark as sold
- Delete
- View analytics

---

### 46. Public Profile Screen

**Purpose:** Let users view another Plaza member’s public identity.

**Content:**
- Profile photo
- Name
- Verification status
- School
- Rating
- Bio
- Active listings
- Reviews
- Joined date

**Actions:**
- Chat
- Report
- Block
- Save profile

---

# 15. Admin Screens

Admin screens should use the same design system but provide denser data views and stronger operational controls.

### 47. Admin Dashboard

**Content:**
- Total users
- Active users
- Pending verifications
- Active listings
- Reported content
- Revenue or transaction summary
- Recent activity
- Quick management shortcuts

---

### 48. Admin Verifications

**Purpose:** Review student and vendor verification submissions.

**Content:**
- Pending verification list
- User details
- Uploaded documents
- Approve
- Reject
- Request resubmission
- Verification history

---

### 49. Admin Reports

**Purpose:** Review reports submitted by users.

**Content:**
- Report queue
- Report type
- Reported account or listing
- Evidence
- Priority
- Assign moderator
- Resolve
- Dismiss
- Suspend account

---

### 50. Admin Users

**Purpose:** Manage registered users.

**Content:**
- Search users
- Filter by role and status
- User details
- Verification state
- Suspension status
- Activity history
- Suspend
- Restore
- Delete

---

### 51. Admin Listings

**Purpose:** Moderate housing and marketplace listings.

**Content:**
- Pending listings
- Published listings
- Rejected listings
- Listing preview
- Approve
- Reject
- Edit
- Remove
- Mark as featured

---

### 52. Admin Announcements

**Purpose:** Publish campus-wide announcements.

**Content:**
- Announcement list
- Create announcement
- Audience selection
- Schedule
- Pin announcement
- Archive announcement

---

### 53. Admin Food

**Purpose:** Manage food vendors, kitchens, meals, and orders.

**Content:**
- Vendor list
- Kitchen status
- Menu items
- Orders
- Approvals
- Suspended vendors
- Performance metrics

---

### 54. Admin Analytics

**Purpose:** Understand platform usage.

**Metrics:**
- Daily active users
- New registrations
- Most-used features
- Popular locations
- Housing demand
- Marketplace activity
- Food orders
- Event ticket sales
- Study material downloads

---

### 55. Admin Events

**Purpose:** Moderate and manage campus events.

**Content:**
- Event approvals
- Published events
- Reported events
- Ticket activity
- Organizer details
- Cancel or remove event

---

### 56. Admin Academics

**Purpose:** Moderate uploaded study materials.

**Content:**
- Pending materials
- Course categories
- Reported files
- Approve
- Reject
- Remove
- Download statistics

---

### 57. Admin Roommates

**Purpose:** Moderate roommate requests and reports.

**Content:**
- Active requests
- Reported requests
- User verification
- Remove request
- Suspend account

---

### 58. Admin Audit

**Purpose:** Maintain a record of administrative actions.

**Content:**
- Admin name
- Action performed
- Affected record
- Timestamp
- Reason
- Search and filters

---

### 59. Admin Push Notifications

**Purpose:** Send targeted notifications to Plaza users.

**Content:**
- Notification title
- Message
- Audience
- Feature/category
- Send now
- Schedule
- Previous notifications
- Delivery results

---

# 16. Global States Every Screen Needs

Every screen should be designed with these states:

1. Loading state  
2. Empty state  
3. Error state  
4. Offline state  
5. Permission denied state  
6. Pull-to-refresh state  
7. Success confirmation  
8. Form validation state  
9. Disabled state  
10. Unauthenticated state where relevant  

# 17. Visual Rules for Every Screen

- Use cream as the primary background.
- Use charcoal for primary text.
- Use amber for primary actions and selected states.
- Use green only for verification, availability, or success.
- Use serif typography for major screen titles.
- Use sans-serif typography for controls, metadata, and descriptions.
- Use 16–24px corner radii for cards and sheets.
- Use generous vertical spacing.
- Keep primary actions visually obvious.
- Avoid excessive gradients, excessive shadows, and dense dashboards.
- Every page should have one clear primary action.
- Every detail page should have a persistent bottom action where appropriate.
- Every destructive action should require confirmation.

This gives us the complete written structure from login through the user app and administration system. The next design phase should generate screens in this order:

1. Authentication  
2. Home shell  
3. Housing and Marketplace  
4. Food and Events  
5. Study and Services  
6. Chats and Profile  
7. Details and create flows  
8. Admin system