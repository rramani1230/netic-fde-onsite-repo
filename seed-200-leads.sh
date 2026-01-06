#!/bin/bash

echo "🗑️  Clearing database..."
sqlite3 leads.db "DELETE FROM leads;"
echo "✅ Database cleared!"
echo ""

BASE_URL="http://localhost:3000/api/leads"

# Arrays for diverse data
FIRST_NAMES=("Sarah" "Michael" "Emily" "David" "Jessica" "Robert" "Amanda" "Christopher" "Michelle" "James" "Lisa" "Daniel" "Karen" "Steven" "Nancy" "Paul" "Jennifer" "Kevin" "Sandra" "Brian" "Betty" "George" "Dorothy" "Kenneth" "Helen" "Jason" "Donna" "Ryan" "Carol" "Justin" "Ruth" "Brandon" "Eric" "Gregory" "Raymond" "Jerry" "Dennis" "Frank" "Peter" "Harold" "Carl" "Arthur" "Henry" "Willie" "Albert" "Joe" "Ralph" "Lawrence" "Eugene" "Samuel" "Patrick" "Sean" "Douglas" "Roger" "Gerald" "Keith" "Nicholas" "Russell" "Bobby" "Philip" "Harry" "Wayne" "Billy" "Steve" "Louis" "Jeremy" "Aaron" "Randy" "Howard" "Eugene" "Carlos" "Russell" "Roy" "Don" "Albert" "Nathan" "Philip" "Kyle" "Douglas")

LAST_NAMES=("Johnson" "Chen" "Rodriguez" "Williams" "Martinez" "Taylor" "Brown" "Davis" "Garcia" "Wilson" "Anderson" "Thomas" "Moore" "Jackson" "White" "Harris" "Martin" "Thompson" "Lee" "Clark" "Lewis" "Walker" "Hall" "Allen" "Young" "King" "Wright" "Lopez" "Hill" "Scott" "Green" "Adams" "Baker" "Nelson" "Carter" "Mitchell" "Perez" "Roberts" "Turner" "Phillips" "Campbell" "Parker" "Evans" "Edwards" "Collins" "Stewart" "Sanchez" "Morris" "Rogers" "Reed" "Cook" "Morgan" "Bell" "Murphy" "Bailey" "Rivera" "Cooper" "Richardson" "Cox" "Howard" "Ward" "Torres" "Peterson" "Gray" "Ramirez" "James" "Watson" "Brooks" "Kelly" "Sanders" "Price" "Bennett" "Wood" "Barnes" "Ross" "Henderson" "Coleman" "Jenkins" "Perry" "Powell" "Long" "Patterson" "Hughes" "Flores" "Washington" "Butler" "Simmons" "Foster" "Gonzales" "Bryant" "Alexander" "Griffin" "Diaz" "Hayes" "Myers" "Ford" "Hamilton" "Graham" "Sullivan" "Wallace")

CITIES=("Santa Clara" "Saratoga" "San Jose" "Palo Alto" "Mountain View" "Sunnyvale" "Cupertino" "Los Gatos" "Milpitas" "Campbell" "Los Altos" "Redwood City")

CATEGORIES=("Bay Area – House Cleaning" "Bay Area – Lawn Care" "Bay Area – Plumbing" "Bay Area – Electrical" "Bay Area – HVAC" "Bay Area – Painting" "Bay Area – Roofing" "Bay Area – Landscaping" "Bay Area – Carpet Cleaning" "Bay Area – Window Cleaning" "Bay Area – Pest Control" "Bay Area – Tree Service" "Bay Area – Gutter Service" "Bay Area – Garage Door" "Bay Area – Fencing" "Bay Area – Deck Service" "Bay Area – Pool Service" "Bay Area – Appliance Repair" "Bay Area – Flooring" "Bay Area – Remodeling")

URGENCIES=("Today" "This Week" "Next Week" "Next Month")

SOURCES=("Angies List Quote Request" "HomeAdvisor Quote Request" "Thumbtack Quote Request")

echo "🌱 Seeding 180 unique leads with varied timestamps..."

# Generate 180 unique leads with timestamps spread over the last 30 days
for i in {1..180}
do
  FIRST_NAME=${FIRST_NAMES[$RANDOM % ${#FIRST_NAMES[@]}]}
  LAST_NAME=${LAST_NAMES[$RANDOM % ${#LAST_NAMES[@]}]}
  CITY=${CITIES[$RANDOM % ${#CITIES[@]}]}
  CATEGORY=${CATEGORIES[$RANDOM % ${#CATEGORIES[@]}]}
  URGENCY=${URGENCIES[$RANDOM % ${#URGENCIES[@]}]}
  SOURCE=${SOURCES[$RANDOM % ${#SOURCES[@]}]}
  
  PHONE="650555$(printf "%04d" $((RANDOM % 10000)))"
  POSTAL_CODE="940$(printf "%02d" $((RANDOM % 100)))"
  FIRST_LOWER=$(echo "$FIRST_NAME" | tr '[:upper:]' '[:lower:]')
  LAST_LOWER=$(echo "$LAST_NAME" | tr '[:upper:]' '[:lower:]')
  EMAIL="${FIRST_LOWER}.${LAST_LOWER}.${i}@email.com"
  CORRELATION_ID=$(uuidgen | tr '[:upper:]' '[:lower:]')
  AL_ACCOUNT_ID=$((100000 + RANDOM % 900000))
  
  STREET_NUM=$((100 + RANDOM % 9900))
  STREET_NAMES=("Main St" "Oak Ave" "Maple Dr" "El Camino Real" "Castro St" "University Ave" "Stevens Creek Blvd" "Saratoga Ave" "Winchester Blvd" "Bascom Ave" "Meridian Ave" "Almaden Expy")
  STREET_NAME=${STREET_NAMES[$RANDOM % ${#STREET_NAMES[@]}]}
  
  DESCRIPTIONS=(
    "Need recurring service for my home."
    "Looking for one-time service ASAP."
    "Interested in getting a quote for this service."
    "Need help with this project soon."
    "Looking for reliable professional service."
    "Want to schedule regular maintenance."
    "Need emergency service for this issue."
    "Seeking consultation and estimate."
    "Please contact me to discuss details."
    "Urgent assistance required."
  )
  DESCRIPTION=${DESCRIPTIONS[$RANDOM % ${#DESCRIPTIONS[@]}]}
  
  # Random timestamp within last 30 days
  DAYS_AGO=$((RANDOM % 30))
  HOURS_AGO=$((RANDOM % 24))
  MINUTES_AGO=$((RANDOM % 60))
  
  curl -X POST "$BASE_URL" -H "Content-Type: application/json" -s -o /dev/null -d "{
    \"FirstName\": \"$FIRST_NAME\",
    \"LastName\": \"$LAST_NAME\",
    \"PhoneNumber\": \"$PHONE\",
    \"PostalAddress\": {
      \"AddressFirstLine\": \"$STREET_NUM $STREET_NAME\",
      \"AddressSecondLine\": \"\",
      \"City\": \"$CITY\",
      \"State\": \"CA\",
      \"PostalCode\": \"$POSTAL_CODE\"
    },
    \"Email\": \"$EMAIL\",
    \"Source\": \"$SOURCE\",
    \"Description\": \"$DESCRIPTION\",
    \"Category\": \"$CATEGORY\",
    \"Urgency\": \"$URGENCY\",
    \"CorrelationId\": \"$CORRELATION_ID\",
    \"ALAccountId\": \"$AL_ACCOUNT_ID\"
  }" > /dev/null 2>&1
  
  # Update the timestamp in the database to be in the past
  sqlite3 leads.db "UPDATE leads SET created_at = datetime('now', '-$DAYS_AGO days', '-$HOURS_AGO hours', '-$MINUTES_AGO minutes') WHERE id = (SELECT MAX(id) FROM leads);" > /dev/null 2>&1
  
  # Progress indicator
  if [ $((i % 20)) -eq 0 ]; then
    echo "Progress: $i/180 leads created..."
  fi
done

echo "✅ 180 unique leads created!"
echo ""
echo "🔄 Adding 20 duplicate leads (10 pairs) with varied timestamps..."
echo ""

# Create 10 duplicate pairs (20 leads total)
# Mix of cross-source and same-source duplicates

DUPLICATE_PAIRS=(
  "Sarah:Johnson:6505559001:sarah.dup1@email.com:100 El Camino Real:Santa Clara:95050:Bay Area – House Cleaning:This Week"
  "Michael:Chen:6505559002:michael.dup2@email.com:200 Saratoga Ave:Saratoga:95070:Bay Area – Lawn Care:Today"
  "Emily:Rodriguez:6505559003:emily.dup3@email.com:300 Castro St:Mountain View:94040:Bay Area – Plumbing:Today"
  "David:Williams:6505559004:david.dup4@email.com:400 University Ave:Palo Alto:94301:Bay Area – Electrical:This Week"
  "Jessica:Martinez:6505559005:jessica.dup5@email.com:500 Stevens Creek Blvd:Cupertino:95014:Bay Area – HVAC:Next Month"
  "Robert:Taylor:6505559006:robert.dup6@email.com:600 Winchester Blvd:San Jose:95128:Bay Area – Painting:Next Week"
  "Amanda:Garcia:6505559007:amanda.dup7@email.com:700 Bascom Ave:San Jose:95128:Bay Area – Roofing:Today"
  "Christopher:Lee:6505559008:chris.dup8@email.com:800 Meridian Ave:San Jose:95120:Bay Area – Landscaping:This Week"
  "Michelle:White:6505559009:michelle.dup9@email.com:900 Almaden Expy:San Jose:95123:Bay Area – Pest Control:Next Week"
  "James:Brown:6505559010:james.dup10@email.com:1000 Main St:Sunnyvale:94086:Bay Area – Tree Service:Next Month"
)

PAIR_NUM=1
for PAIR_DATA in "${DUPLICATE_PAIRS[@]}"
do
  IFS=':' read -r FIRST LAST PHONE EMAIL ADDRESS CITY ZIP CATEGORY URGENCY <<< "$PAIR_DATA"
  
  # Determine if cross-source or same-source
  if [ $((PAIR_NUM % 3)) -eq 0 ]; then
    # Same-source duplicate
    SOURCE1="Angies List Quote Request"
    SOURCE2="Angies List Quote Request"
    DUP_TYPE="same_source"
  else
    # Cross-source duplicate
    SOURCES_PAIR=("Angies List Quote Request:HomeAdvisor Quote Request" "HomeAdvisor Quote Request:Thumbtack Quote Request" "Thumbtack Quote Request:Angies List Quote Request")
    SELECTED_SOURCES=${SOURCES_PAIR[$RANDOM % ${#SOURCES_PAIR[@]}]}
    IFS=':' read -r SOURCE1 SOURCE2 <<< "$SELECTED_SOURCES"
    DUP_TYPE="exact_cross_source"
  fi
  
  # First lead (original)
  DAYS_AGO=$((2 + RANDOM % 10))
  HOURS_AGO=$((RANDOM % 24))
  
  curl -X POST "$BASE_URL" -H "Content-Type: application/json" -s -o /dev/null -d "{
    \"FirstName\": \"$FIRST\",
    \"LastName\": \"$LAST\",
    \"PhoneNumber\": \"$PHONE\",
    \"PostalAddress\": {
      \"AddressFirstLine\": \"$ADDRESS\",
      \"AddressSecondLine\": \"\",
      \"City\": \"$CITY\",
      \"State\": \"CA\",
      \"PostalCode\": \"$ZIP\"
    },
    \"Email\": \"$EMAIL\",
    \"Source\": \"$SOURCE1\",
    \"Description\": \"Need service for my home.\",
    \"Category\": \"$CATEGORY\",
    \"Urgency\": \"$URGENCY\",
    \"CorrelationId\": \"$(uuidgen | tr '[:upper:]' '[:lower:]')\",
    \"ALAccountId\": \"$((900000 + PAIR_NUM * 2 - 1))\"
  }" > /dev/null 2>&1
  
  ORIGINAL_ID=$(sqlite3 leads.db "SELECT MAX(id) FROM leads;")
  sqlite3 leads.db "UPDATE leads SET created_at = datetime('now', '-$DAYS_AGO days', '-$HOURS_AGO hours') WHERE id = $ORIGINAL_ID;" > /dev/null 2>&1
  
  # Second lead (duplicate)
  HOURS_LATER=$((HOURS_AGO - 2))
  if [ $HOURS_LATER -lt 0 ]; then
    HOURS_LATER=0
  fi
  
  curl -X POST "$BASE_URL" -H "Content-Type: application/json" -s -o /dev/null -d "{
    \"FirstName\": \"$FIRST\",
    \"LastName\": \"$LAST\",
    \"PhoneNumber\": \"$PHONE\",
    \"PostalAddress\": {
      \"AddressFirstLine\": \"$ADDRESS\",
      \"AddressSecondLine\": \"\",
      \"City\": \"$CITY\",
      \"State\": \"CA\",
      \"PostalCode\": \"$ZIP\"
    },
    \"Email\": \"$EMAIL\",
    \"Source\": \"$SOURCE2\",
    \"Description\": \"Need service for my home urgently.\",
    \"Category\": \"$CATEGORY\",
    \"Urgency\": \"$URGENCY\",
    \"CorrelationId\": \"$(uuidgen | tr '[:upper:]' '[:lower:]')\",
    \"ALAccountId\": \"$((900000 + PAIR_NUM * 2))\"
  }" > /dev/null 2>&1
  
  DUPLICATE_ID=$(sqlite3 leads.db "SELECT MAX(id) FROM leads;")
  sqlite3 leads.db "UPDATE leads SET created_at = datetime('now', '-$DAYS_AGO days', '-$HOURS_LATER hours'), is_duplicate = 1, duplicate_of_id = $ORIGINAL_ID, duplicate_type = '$DUP_TYPE' WHERE id = $DUPLICATE_ID;" > /dev/null 2>&1
  
  echo "Pair $PAIR_NUM: $FIRST $LAST ($DUP_TYPE)"
  
  PAIR_NUM=$((PAIR_NUM + 1))
done

echo ""
echo "✅ Seeding complete!"
echo ""
echo "📊 Summary:"
echo "- 180 unique leads"
echo "- 20 duplicate leads (10 pairs)"
echo "- ~7 cross-source duplicate pairs"
echo "- ~3 same-source duplicate pairs"
echo "- Total: 200 leads in database"
echo "- Expected: 10 duplicates detected"
echo "- Expected rebate value: \$600 (10 duplicates × \$60)"
echo ""
echo "📈 Analytics Data:"
echo "- 20 different service categories"
echo "- 3 lead sources (Angi, HomeAdvisor, Thumbtack)"
echo "- 12 Bay Area cities"
echo "- 4 urgency levels"
echo "- Timestamps spread over last 30 days"
echo ""
echo "🔗 View dashboard: http://localhost:3000/dashboard.html"
echo "🔗 View analytics: http://localhost:3000/analytics.html"
echo "🔗 View duplicates: http://localhost:3000/api/duplicates"
