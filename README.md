# FoodTrack

FoodTrack is a nutrition tracking and personalized food recommendation application developed using Flutter and Supabase. It helps users monitor their daily food consumption, manage their nutritional intake, and discover food options based on their dietary preferences, nutritional goals, and restrictions.

The application combines a shared food catalog, meal logging, nutrition monitoring, and personalized recommendations into a single platform. It also integrates external food databases to provide users with access to a wider range of food and nutritional information.

## Project Objectives

- Provide a convenient platform for recording and monitoring daily food consumption.
- Help users understand their nutritional intake and progress toward their personal nutrition goals.
- Provide personalized food recommendations based on individual preferences and dietary restrictions.
- Maintain an accessible and expandable food catalog through user contributions and external food databases.
- Protect personal information through secure authentication, database access policies, and account data management.

## Core Features

### 1. User Authentication and Profile Management

Users can create and manage their personal accounts through Supabase Authentication.

- Account registration and email confirmation
- Secure login and logout
- Password recovery and reset
- Personal profile management
- Dietary preference configuration
- Allergy and food dislike management
- Personalized nutrition targets

### 2. Food Logging and Meal History

Users can record the foods they consume and monitor their nutritional intake.

- Add, view, update, and delete meal entries
- Configure food serving quantities
- View previously logged meals
- Access paginated meal history
- Preserve nutritional information recorded at the time of logging

Meal entries maintain their original per-serving nutritional values. Changes to the shared food catalog do not retroactively modify previously recorded meals.

### 3. Nutrition Monitoring and Reports

FoodTrack allows users to monitor their food consumption and compare their recorded nutritional intake with their personal goals.

- Nutritional intake summaries
- Personal nutrition target monitoring
- Historical food consumption records
- Time zone-aware nutritional reporting
- Consistent historical nutrition calculations

### 4. Personalized Food Recommendations

The For You feature provides personalized food suggestions based on information configured in the user's profile.

Recommendations consider:

- Dietary preferences
- Food allergies
- Disliked foods
- Available nutritional information

The system ranks up to 20 eligible foods from the shared catalog. Newly imported foods may become eligible for recommendations after being saved to the catalog.

Recommendation history is retained for 90 days and contains only event metadata and recommended food identifiers.

Food recommendations are intended to support informed food choices and are not a substitute for professional medical or dietary advice.

### 5. Shared Food Catalog

FoodTrack maintains a shared food catalog that allows users to discover and contribute food records.

- Browse and search available foods
- View nutritional information and serving details
- Add custom food records
- Contribute foods to the shared catalog
- Upload optional food images
- Import food information from supported external databases

New user-contributed foods are public by default. Previously created private food records remain private.

Food records remain unverified until their nutritional and allergen references have been reviewed and documented.

### 6. Online Food Search

FoodTrack integrates external food information providers to expand its available food catalog.

| Provider | Purpose |
|---|---|
| USDA FoodData Central | Food composition and nutritional information |
| Open Food Facts | Food products, nutritional information, and available product images |
| Wikimedia Commons | Supplementary food images with attribution and licensing information |

External food records are saved to the shared catalog only when selected by a user. Duplicate imports are prevented through unique source and external identifier combinations.

Images retrieved from Wikimedia Commons may not represent an exact match for the selected food.

### 7. Recipe and Custom Food Management

Users can contribute their own foods and recipes to the platform.

- Create recipes using existing catalog ingredients
- Calculate recipe nutrition from selected ingredients
- Search external databases for nutritional information
- Manually enter nutrition values when online information is unavailable
- Attach optional food images

Manually entered nutritional information remains unverified until reviewed.

### 8. Favorites

Users can save frequently consumed or preferred foods for convenient access.

Favorites are maintained separately from meal history, allowing users to access saved foods without recording them as consumed meals.

### 9. Account Privacy and Data Management

FoodTrack provides users with control over their personal information.

- Private account records protected by database access policies
- Personal data export in JSON format
- Account deletion with password reauthentication
- Secure storage of pending profile changes
- Automatic expiration of recommendation history

Exported files may contain sensitive personal information and should be stored and shared responsibly.

## Technology Stack

| Component | Technology |
|---|---|
| Application Framework | Flutter |
| Programming Language | Dart |
| Backend Platform | Supabase |
| Database | PostgreSQL |
| Authentication | Supabase Auth |
| File Storage | Supabase Storage |
| Server-side Functions | Supabase Edge Functions |
| Database Security | Row-Level Security (RLS) |
| Food Information | USDA FoodData Central and Open Food Facts |
| Supplementary Images | Wikimedia Commons |
| Local Data Protection | Platform secure storage |

## System Architecture

FoodTrack uses a client-server architecture in which the Flutter application communicates with Supabase for authentication, database operations, file storage, and server-side processing.

The application is responsible for the user interface, user interactions, food logging, and presentation of nutritional information. Supabase manages persistent data, authentication, access control, and protected backend operations.

External food information is retrieved from supported providers when requested by the user. Sensitive API credentials and privileged database operations are handled through server-side functions where applicable.

### Main System Components

| Component | Responsibility |
|---|---|
| Flutter Application | User interface and application interactions |
| Supabase Authentication | Account authentication and session management |
| PostgreSQL Database | Storage of food, profile, meal, and nutrition records |
| Supabase Storage | Storage of user-uploaded food images |
| Edge Functions | Protected API requests and account deletion |
| Recommendation Logic | Filtering and ranking eligible food records |
| External Food Providers | Supplementary nutritional and food information |

## Data Security and Privacy

FoodTrack implements several measures to protect user information and maintain data integrity.

- Row-Level Security policies restrict unauthorized access to personal records.
- Public application credentials are separated from privileged backend credentials.
- Service-role credentials are never embedded in the Flutter application.
- Account deletion requires recent password reauthentication.
- Pending profile changes are encrypted using platform secure storage.
- Historical meal nutrition is preserved independently of catalog updates.
- Recommendation history is automatically deleted after 90 days.
- Android application-data backups are disabled to protect device-bound encryption keys.

Shared food records and images are intentionally accessible according to their configured visibility and storage policies.

Deleted account records are removed from the live database. Managed backups may retain deleted information until the configured backup retention period expires.

## Installation and Setup

### Prerequisites

Before running the application, ensure that the following are installed or available:

- Flutter SDK
- Dart SDK
- Git
- Node.js and npm
- Supabase account
- Supabase CLI through npm
- Docker for local Supabase development
- PostgreSQL client tools for database regression testing
- Android development tools for Android builds

### 1. Install Application Dependencies

Open a terminal in the project directory and run:

`flutter pub get`

### 2. Configure Supabase

Create a Supabase project and authenticate using the Supabase CLI:

`npx supabase login`

Link the local project to the hosted Supabase project:

`npx supabase link --project-ref YOUR_PROJECT_REF`

Apply the database migrations:

`npx supabase db push`

The database schema and food-image storage configuration are maintained in `supabase/migrations`.

Seed reviewed food records through a follow-up migration. Nutritional values must correspond to each food's defined serving.

### 3. Configure Application Credentials

Run the application with the Supabase project URL and publishable or anonymous key:

```bash
flutter run --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_OR_ANON_KEY
```

Only public application credentials should be supplied to Flutter.

Never include the Supabase service-role key in the application source code.

If the required configuration is missing, FoodTrack displays a configuration screen instead of initializing Supabase-dependent repositories.

### 4. Configure External Food Search

Obtain a USDA FoodData Central API key and configure it as a Supabase Edge Function secret.

```bash
npx supabase secrets set USDA_API_KEY=YOUR_FOODDATA_CENTRAL_API_KEY
npx supabase functions deploy usda-food-search
npx supabase db push
```

The USDA API key is accessed only by the Edge Function. Requests from the application use the authenticated user's session.

Open Food Facts information is retrieved on demand and attributed according to its ODbL license.

### 5. Configure Account Deletion

Deploy the account deletion function before applying its associated migration.

```bash
npx supabase functions deploy delete-account
npx supabase db push
```

Confirm that `SUPABASE_SERVICE_ROLE_KEY` is available in the Supabase Edge Function environment.

Account deletion requires password reauthentication within the previous 15 minutes.

The database deletion trigger removes dependent records within the same transaction as the authentication account deletion. This prevents partial data removal if authentication account deletion fails.

### 6. Configure Email Authentication

In the hosted Supabase dashboard, navigate to:

**Authentication > URL Configuration > Additional Redirect URLs**

Add the following native application callback:

`foodtrack://auth`

Also add the origin of each deployed web application.

Browser builds return users to the web origin that initiated the email request. Native builds receive authentication callbacks through the application's registered deep link.

Keep the Supabase confirmation URL in the password recovery email template so that authentication links can be verified before redirecting.

For PKCE authentication, request and open the recovery link using the same application installation or browser profile.

## Food Image Storage

User-uploaded food images are stored in the shared `food-images` Supabase Storage bucket.

- Maximum supported image size: 5 MB
- Only the food creator can attach an image to their food post.
- Imported Open Food Facts images retain their available HTTPS source URLs.
- Wikimedia Commons images include applicable attribution and license information.

## Testing and Quality Assurance

### Application Testing

Run static analysis to identify potential coding issues:

`flutter analyze`

Run the available Flutter tests:

`flutter test`

### Database Regression Testing

Database regression scripts are located in `supabase/tests`.

Start a local Supabase environment and apply the migrations:

```bash
npx supabase start
npx supabase db reset
```

Run the following regression scripts against the local database:

```bash
psql --set ON_ERROR_STOP=1 --file supabase/tests/rls.sql "postgresql://postgres:postgres@127.0.0.1:54322/postgres"

psql --set ON_ERROR_STOP=1 --file supabase/tests/recommendation_privacy.sql "postgresql://postgres:postgres@127.0.0.1:54322/postgres"

psql --set ON_ERROR_STOP=1 --file supabase/tests/account_deletion.sql "postgresql://postgres:postgres@127.0.0.1:54322/postgres"

psql --set ON_ERROR_STOP=1 --file supabase/tests/reporting_timezones.sql "postgresql://postgres:postgres@127.0.0.1:54322/postgres"
```

These scripts verify:

- Database access restrictions
- Recommendation history privacy
- Account deletion behavior
- Time zone-aware reporting

Run database regression scripts only against local or disposable staging environments. The scripts create synthetic users and roll back their test fixtures.

Do not execute these regression scripts against the production database.

### Pre-release Validation

Before releasing the application, verify the following:

- Account registration and email confirmation
- Login, logout, and password recovery
- Food and meal record management
- Nutrition calculations and historical snapshots
- Personalized recommendation filtering
- Shared and private food visibility
- External food search and duplicate prevention
- Food image uploads
- Personal data export
- Account deletion
- Row-Level Security using two separate user accounts
- Rejection of expired or previously used recovery links

## Android Release Build

Generate an Android upload key:

```bash
keytool -genkeypair -v -keystore android/upload-keystore.jks -alias upload -keyalg RSA -keysize 2048 -validity 10000
```

Copy `android/key.properties.example` to `android/key.properties` and configure the corresponding signing credentials.

Build the release APK:

```bash
flutter build apk --release --dart-define=SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co --dart-define=SUPABASE_ANON_KEY=YOUR_PUBLISHABLE_OR_ANON_KEY
```

Release builds require valid signing credentials and do not fall back to the debug signing key.

Keep the following files outside source control:

- `android/upload-keystore.jks`
- `android/key.properties`

Maintain a secure backup of the upload key and its credentials.

## Platform Requirements

- Web deployments require HTTPS or localhost for browser secure-storage functionality.
- Linux desktop builds require the Secret Service/libsecret runtime and development libraries.
- Native email authentication requires the registered `foodtrack://auth` callback.
- Hosted Supabase authentication settings must be configured separately from the local `supabase/config.toml` file.

## System Limitations

- Nutritional accuracy depends on the quality and completeness of available food information.
- User-contributed food records may contain unverified nutritional or allergen information.
- Personalized recommendations depend on the accuracy of user-configured preferences and available catalog records.
- External food search depends on provider availability and network connectivity.
- Supplementary food images may not exactly represent the selected food.
- Historical nutrition changes made before the meal snapshot migration cannot be reconstructed.
- FoodTrack is a nutrition monitoring and recommendation tool, not a medical diagnosis or treatment application.

## External Data Sources and Attribution

FoodTrack uses information from the following external providers:

- [USDA FoodData Central](https://fdc.nal.usda.gov/)
- [Open Food Facts](https://world.openfoodfacts.org/)
- [Wikimedia Commons](https://commons.wikimedia.org/)

Open Food Facts data is attributed under the Open Database License (ODbL). Wikimedia Commons images retain their applicable creator attribution and licensing information.

## About the Project

FoodTrack was developed as an academic software development project that applies mobile application development, database management, personalized recommendations, and secure backend integration to everyday nutrition monitoring.

The project aims to make food logging and nutritional information more accessible while promoting informed food choices and responsible management of personal data.
