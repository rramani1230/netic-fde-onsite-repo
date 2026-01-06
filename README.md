# Angi Lead Processing Server

A Node.js API server that receives Angi service leads from multiple sources, detects duplicates, stores them in SQLite, and sends automated email responses. Includes a real-time analytics dashboard for monitoring lead flow and duplicate detection.

## Features

- **Lead Ingestion**: RESTful API endpoint to receive leads from multiple sources (Angi, HomeAdvisor, Thumbtack)
- **Duplicate Detection**: Intelligent duplicate detection with two strategies:
  - **Cross-Source Duplicates**: Same customer from different lead sources (eligible for $60 rebate per duplicate)
  - **Same-Source Duplicates**: Repeated submissions from the same source
- **Automated Email**: Sends confirmation emails to leads using Nodemailer
- **SQLite Database**: Persistent storage with full lead history and duplicate tracking
- **Analytics Dashboard**: Real-time web dashboard with charts and statistics
- **Testing Scripts**: Bash scripts to seed test data and simulate duplicate scenarios

## Tech Stack

- **Backend**: Node.js, Express.js
- **Database**: SQLite (better-sqlite3)
- **Email**: Nodemailer (Gmail SMTP)
- **Frontend**: Vanilla JavaScript, Chart.js
- **Environment**: dotenv for configuration

## Quick Setup

### 1. Install Dependencies
```bash
npm install
```

### 2. Configure Email
Create a `.env` file (copy from `.env.example`):
```bash
cp .env.example .env
```

Edit `.env` with your Gmail credentials:
```env
EMAIL=your-email@gmail.com
EMAIL_PASSWORD=your-gmail-app-password
PORT=3000
```

**Get Gmail App Password:**
1. Go to https://myaccount.google.com/apppasswords
2. Create a new app password
3. Copy it to `EMAIL_PASSWORD` in `.env`

### 3. Start Server
```bash
npm start
```

Server runs at `http://localhost:3000`

### 4. Setup ngrok (Optional - for external access)
```bash
# Install ngrok
brew install ngrok

# Start tunnel
ngrok http 3000
```

ngrok gives you a public URL like `https://abc123.ngrok.io` that forwards to your local server.

## API Endpoints

### POST `/api/leads`
Receive and process a new lead.

**Request Body:**
```json
{
  "FirstName": "Bob",
  "LastName": "Builder",
  "PhoneNumber": "5554332646",
  "PostalAddress": {
    "AddressFirstLine": "123 Main St.",
    "AddressSecondLine": "",
    "City": "Indianapolis",
    "State": "IN",
    "PostalCode": "46203"
  },
  "Email": "bob.builder@gmail.com",
  "Source": "Angies List Quote Request",
  "Description": "Looking for recurring house cleaning services.",
  "Category": "Indianapolis – House Cleaning",
  "Urgency": "This Week",
  "CorrelationId": "61a7de56-dba3-4e59-8e2a-3fa827f84f7f",
  "ALAccountId": "123456"
}
```

**Response:**
```json
{
  "success": true,
  "message": "Lead received and email sent",
  "leadId": 42,
  "leadCount": 100,
  "duplicate": {
    "type": "exact_cross_source",
    "originalLeadId": 35
  }
}
```

### GET `/api/leads`
Retrieve all leads.

**Response:**
```json
{
  "total": 100,
  "leads": [...]
}
```

### GET `/api/duplicates`
Get duplicate statistics and list of duplicate leads.

**Response:**
```json
{
  "stats": {
    "totalDuplicates": 15,
    "crossSourceDuplicates": 10,
    "sameSourceDuplicates": 5,
    "uniqueDuplicateGroups": 8,
    "estimatedRebateValue": "480.00"
  },
  "duplicates": [...]
}
```

### GET `/health`
Health check endpoint.

**Response:**
```json
{
  "status": "ok",
  "leadsReceived": 100
}
```

### GET `/dashboard.html`
Visual analytics dashboard (web interface).

## Duplicate Detection Logic

### Cross-Source Duplicates
Detected when a lead matches an existing lead from a **different source** within 24 hours:
- Same email
- Same phone number
- Same category
- Different source

**Business Value**: Eligible for $60 rebate per duplicate from Angi.

### Same-Source Duplicates
Detected when a lead matches an existing lead from the **same source** within 24 hours:
- Same email
- Same phone number
- Same category
- Same city, state, and address
- Same source

## Testing

### Manual Test with curl
```bash
curl -X POST http://localhost:3000/api/leads \
  -H "Content-Type: application/json" \
  -d '{
    "FirstName":"Bob",
    "LastName":"Builder",
    "PhoneNumber":"5554332646",
    "PostalAddress":{
      "AddressFirstLine":"123 Main St.",
      "AddressSecondLine":"",
      "City":"Indianapolis",
      "State":"IN",
      "PostalCode":"46203"
    },
    "Email":"bob.builder@gmail.com",
    "Source":"Angies List Quote Request",
    "Description":"Looking for recurring house cleaning services.",
    "Category":"Indianapolis – House Cleaning",
    "Urgency":"This Week",
    "CorrelationId":"61a7de56-dba3-4e59-8e2a-3fa827f84f7f",
    "ALAccountId":"123456"
  }'
```

### Automated Test Scripts

#### Send 100 Random Test Leads
```bash
./send-test-data.sh
```
Generates 100 unique leads with random names, addresses, and service categories.

#### Seed Duplicate Test Data
```bash
./seed-duplicates.sh
```
Creates specific duplicate scenarios:
- 3 cross-source duplicate pairs
- 2 same-source duplicate pairs
- 1 triple cross-source duplicate (same lead from 3 sources)

#### Other Seed Scripts
```bash
./seed-200-leads.sh      # Generate 200 test leads
./seed-bay-area.sh       # Generate Bay Area specific leads
./reset-and-seed-clean.sh # Reset database and seed fresh data
```

## Dashboard

Access the visual dashboard at `http://localhost:3000/dashboard.html`

**Features:**
- **Overview Tab**: Quick stats and recent leads
- **All Leads Tab**: Complete lead list with filtering
- **Duplicates Tab**: Detailed duplicate analysis
- **Analytics Tab**: Charts and visualizations
  - Lead sources distribution
  - Urgency breakdown
  - Top service categories
  - Geographic distribution
  - Time series analysis
  - Duplicate composition

## Database Schema

The SQLite database (`leads.db`) contains a single `leads` table:

```sql
CREATE TABLE leads (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  first_name TEXT,
  last_name TEXT,
  phone_number TEXT,
  email TEXT,
  address_first_line TEXT,
  address_second_line TEXT,
  city TEXT,
  state TEXT,
  postal_code TEXT,
  source TEXT,
  description TEXT,
  category TEXT,
  urgency TEXT,
  correlation_id TEXT UNIQUE,
  al_account_id TEXT,
  raw_json TEXT,
  is_duplicate INTEGER DEFAULT 0,
  duplicate_of_id INTEGER,
  duplicate_type TEXT,
  created_at DATETIME DEFAULT CURRENT_TIMESTAMP
)
```

## Project Structure

```
.
├── server.js                    # Main Express server
├── package.json                 # Dependencies
├── .env.example                 # Environment template
├── leads.db                     # SQLite database (auto-created)
├── public/
│   └── dashboard.html          # Analytics dashboard
├── send-test-data.sh           # Generate 100 test leads
├── seed-duplicates.sh          # Seed duplicate scenarios
├── seed-200-leads.sh           # Generate 200 test leads
├── seed-bay-area.sh            # Bay Area specific leads
└── reset-and-seed-clean.sh     # Reset and seed fresh data
```

## How It Works

1. **Lead Received**: POST request arrives at `/api/leads`
2. **Duplicate Check**: System checks for duplicates in last 24 hours
3. **Database Insert**: Lead stored with duplicate metadata
4. **Email Sent**: Automated confirmation email sent to customer
5. **Response**: JSON response with lead ID and duplicate status
6. **Dashboard Update**: Real-time stats available on dashboard

## Email Template

Customers receive an automated email:

```
Hello [FirstName] [LastName],

Thank you for reaching out! We received your request for [Category].

We'll contact you soon to schedule an appointment.

Best regards,
The Service Team

Reference: [CorrelationId]
```

## Development Notes

- Database is created automatically on first run
- All timestamps are in UTC
- Duplicate detection window is 24 hours
- Email sending is synchronous (waits for confirmation)
- CORS is not configured (add if needed for external frontends)

## Troubleshooting

**Email not sending:**
- Verify Gmail App Password is correct
- Check that 2FA is enabled on Gmail account
- Ensure less secure app access is not blocking

**Database errors:**
- Delete `leads.db` to reset database
- Check file permissions in project directory

**Port already in use:**
- Change `PORT` in `.env` file
- Kill existing process: `lsof -ti:3000 | xargs kill`

## License

MIT
