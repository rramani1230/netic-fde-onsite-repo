require('dotenv').config();
const express = require('express');
const nodemailer = require('nodemailer');
const Database = require('better-sqlite3');

const app = express();
app.use(express.json());
app.use(express.static('public'));

const db = new Database('leads.db');

db.exec(`
  CREATE TABLE IF NOT EXISTS leads (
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
`);

function checkForDuplicates(lead) {
  const twentyFourHoursAgo = new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString();
  
  const crossSourceDuplicate = db.prepare(`
    SELECT id, source FROM leads 
    WHERE email = ? 
    AND phone_number = ? 
    AND category = ? 
    AND source != ? 
    AND created_at > ?
    ORDER BY created_at ASC
    LIMIT 1
  `).get(lead.Email, lead.PhoneNumber, lead.Category, lead.Source, twentyFourHoursAgo);
  
  if (crossSourceDuplicate) {
    return { isDuplicate: true, duplicateOfId: crossSourceDuplicate.id, type: 'exact_cross_source' };
  }
  
  const sameSourceDuplicate = db.prepare(`
    SELECT id FROM leads 
    WHERE email = ? 
    AND phone_number = ? 
    AND category = ? 
    AND city = ? 
    AND state = ? 
    AND address_first_line = ? 
    AND source = ? 
    AND created_at > ?
    ORDER BY created_at ASC
    LIMIT 1
  `).get(
    lead.Email, 
    lead.PhoneNumber, 
    lead.Category, 
    lead.PostalAddress?.City,
    lead.PostalAddress?.State,
    lead.PostalAddress?.AddressFirstLine,
    lead.Source, 
    twentyFourHoursAgo
  );
  
  if (sameSourceDuplicate) {
    return { isDuplicate: true, duplicateOfId: sameSourceDuplicate.id, type: 'same_source' };
  }
  
  return { isDuplicate: false };
}

function validateLeadSchema(lead) {
  const requiredFields = [
    'FirstName',
    'LastName',
    'Email',
    'PhoneNumber',
    'Source',
    'Category'
  ];
  
  const optionalImportantFields = [
    'PostalAddress',
    'Description',
    'Urgency',
    'CorrelationId',
    'ALAccountId'
  ];
  
  const validation = {
    isValid: true,
    missingRequired: [],
    missingOptional: [],
    unexpectedFields: []
  };
  
  requiredFields.forEach(field => {
    if (!lead[field] || lead[field] === '') {
      validation.isValid = false;
      validation.missingRequired.push(field);
    }
  });
  
  optionalImportantFields.forEach(field => {
    if (!lead[field]) {
      validation.missingOptional.push(field);
    }
  });
  
  const knownFields = [...requiredFields, ...optionalImportantFields];
  Object.keys(lead).forEach(field => {
    if (!knownFields.includes(field)) {
      validation.unexpectedFields.push(field);
    }
  });
  
  if (lead.Email && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(lead.Email)) {
    validation.isValid = false;
    validation.invalidEmail = true;
  }
  
  if (lead.PhoneNumber && !/^\d{10,15}$/.test(lead.PhoneNumber.replace(/[\s\-\(\)]/g, ''))) {
    validation.invalidPhone = true;
  }
  
  return validation;
}

const transporter = nodemailer.createTransport({
  host: 'smtp.gmail.com',
  port: 587,
  secure: false,
  auth: {
    user: process.env.EMAIL,
    pass: process.env.EMAIL_PASSWORD
  }
});

app.post('/api/leads', async (req, res) => {
  try {
    const lead = req.body;
    
    const validation = validateLeadSchema(lead);
    
    if (!validation.isValid) {
      console.error('❌ VALIDATION FAILED:', {
        missingRequired: validation.missingRequired,
        invalidEmail: validation.invalidEmail,
        lead: lead.Email || 'unknown'
      });
      return res.status(400).json({
        success: false,
        error: 'Invalid lead data',
        validation: {
          missingRequired: validation.missingRequired,
          invalidEmail: validation.invalidEmail
        }
      });
    }
    
    if (validation.missingOptional.length > 0) {
      console.warn('⚠️  Missing optional fields:', validation.missingOptional, 'for lead:', lead.Email);
    }
    
    if (validation.unexpectedFields.length > 0) {
      console.warn('⚠️  SCHEMA CHANGE DETECTED - Unexpected fields:', validation.unexpectedFields, 'for lead:', lead.Email);
    }
    
    if (validation.invalidPhone) {
      console.warn('⚠️  Invalid phone format:', lead.PhoneNumber, 'for lead:', lead.Email);
    }
    
    const duplicateCheck = checkForDuplicates(lead);
    
    const insert = db.prepare(`
      INSERT INTO leads (
        first_name, last_name, phone_number, email,
        address_first_line, address_second_line, city, state, postal_code,
        source, description, category, urgency, correlation_id, al_account_id, raw_json,
        is_duplicate, duplicate_of_id, duplicate_type
      ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
    `);
    
    const result = insert.run(
      lead.FirstName,
      lead.LastName,
      lead.PhoneNumber,
      lead.Email,
      lead.PostalAddress?.AddressFirstLine,
      lead.PostalAddress?.AddressSecondLine || '',
      lead.PostalAddress?.City,
      lead.PostalAddress?.State,
      lead.PostalAddress?.PostalCode,
      lead.Source,
      lead.Description,
      lead.Category,
      lead.Urgency,
      lead.CorrelationId,
      lead.ALAccountId,
      JSON.stringify(req.body),
      duplicateCheck.isDuplicate ? 1 : 0,
      duplicateCheck.duplicateOfId || null,
      duplicateCheck.type || null
    );
    
    console.log(`Received lead from ${lead.Email} (ID: ${result.lastInsertRowid})${duplicateCheck.isDuplicate ? ' - DUPLICATE: ' + duplicateCheck.type : ''}`);
    
    const emailMessage = `Hello ${lead.FirstName} ${lead.LastName},

Thank you for reaching out! We received your request for ${lead.Category}.

We'll contact you soon to schedule an appointment.

Best regards,
The Service Team

Reference: ${lead.CorrelationId}`;
    
    await transporter.sendMail({
      from: process.env.EMAIL,
      to: lead.Email,
      subject: 'We received your service request',
      text: emailMessage
    });
    
    console.log(`Email sent to ${lead.Email}`);
    
    const count = db.prepare('SELECT COUNT(*) as count FROM leads').get();
    
    res.status(200).json({ 
      success: true, 
      message: 'Lead received and email sent',
      leadId: result.lastInsertRowid,
      leadCount: count.count,
      duplicate: duplicateCheck.isDuplicate ? {
        type: duplicateCheck.type,
        originalLeadId: duplicateCheck.duplicateOfId
      } : null
    });
    
  } catch (error) {
    console.error('Error:', error.message);
    res.status(500).json({ success: false, error: error.message });
  }
});

app.get('/health', (req, res) => {
  const count = db.prepare('SELECT COUNT(*) as count FROM leads').get();
  res.json({ status: 'ok', leadsReceived: count.count });
});

app.get('/api/leads', (req, res) => {
  const leads = db.prepare('SELECT * FROM leads ORDER BY created_at DESC').all();
  res.json({ total: leads.length, leads });
});

app.get('/api/duplicates', (req, res) => {
  const duplicates = db.prepare(`
    SELECT 
      d.*,
      o.email as original_email,
      o.source as original_source,
      o.created_at as original_created_at
    FROM leads d
    LEFT JOIN leads o ON d.duplicate_of_id = o.id
    WHERE d.is_duplicate = 1
    ORDER BY d.created_at DESC
  `).all();
  
  const stats = db.prepare(`
    SELECT 
      COUNT(*) as total_duplicates,
      SUM(CASE WHEN duplicate_type = 'exact_cross_source' THEN 1 ELSE 0 END) as cross_source_count,
      SUM(CASE WHEN duplicate_type = 'same_source' THEN 1 ELSE 0 END) as same_source_count
    FROM leads 
    WHERE is_duplicate = 1
  `).get();
  
  const uniqueDuplicateGroups = db.prepare(`
    SELECT COUNT(DISTINCT duplicate_of_id) as unique_groups
    FROM leads
    WHERE is_duplicate = 1
  `).get();
  
  res.json({ 
    stats: {
      totalDuplicates: stats.total_duplicates || 0,
      crossSourceDuplicates: stats.cross_source_count || 0,
      sameSourceDuplicates: stats.same_source_count || 0,
      uniqueDuplicateGroups: uniqueDuplicateGroups.unique_groups || 0,
      estimatedRebateValue: ((uniqueDuplicateGroups.unique_groups || 0) * 60).toFixed(2)
    },
    duplicates 
  });
});

const PORT = process.env.PORT || 3000;
app.listen(PORT, () => {
  console.log(`Server running on http://localhost:${PORT}`);
  console.log(`POST endpoint: http://localhost:${PORT}/api/leads`);
  console.log(`Duplicates dashboard: http://localhost:${PORT}/api/duplicates`);
  console.log(`Visual Dashboard: http://localhost:${PORT}/dashboard.html`);
});
