PRAGMA foreign_keys=ON;
PRAGMA user_version=2;
CREATE TABLE settings(
 id INTEGER PRIMARY KEY CHECK(id=1), ledger TEXT UNIQUE NOT NULL,
 currency TEXT NOT NULL CHECK(currency GLOB '[A-Z][A-Z][A-Z]'),
 digits INTEGER NOT NULL CHECK(digits BETWEEN 0 AND 4),
 locked_at TEXT NOT NULL, zone TEXT NOT NULL, reminders INTEGER DEFAULT 0
) STRICT;
CREATE TRIGGER lock_insert BEFORE INSERT ON settings WHEN EXISTS(SELECT 1 FROM settings)
 BEGIN SELECT RAISE(ABORT,'already initialized'); END;
CREATE TRIGGER lock_update BEFORE UPDATE OF ledger,currency,digits,locked_at ON settings
 BEGIN SELECT RAISE(ABORT,'currency locked'); END;
CREATE TRIGGER lock_delete BEFORE DELETE ON settings
 BEGIN SELECT RAISE(ABORT,'currency locked'); END;
CREATE TABLE accounts(id TEXT PRIMARY KEY,name TEXT NOT NULL,kind TEXT NOT NULL CHECK(kind IN ('bank','cash','wallet')),archived INTEGER DEFAULT 0) STRICT;
CREATE TRIGGER setup_first BEFORE INSERT ON accounts WHEN NOT EXISTS(SELECT 1 FROM settings)
 BEGIN SELECT RAISE(ABORT,'choose currency'); END;
CREATE TABLE categories(id TEXT PRIMARY KEY,name TEXT NOT NULL,icon TEXT) STRICT;
-- Positive amount moves from src to dst. NULL denotes the outside world.
CREATE TABLE transactions(
 id TEXT PRIMARY KEY,kind TEXT NOT NULL CHECK(kind IN ('opening','adjust','income','expense','transfer','person','debt','investment')),
 src TEXT REFERENCES accounts,dst TEXT REFERENCES accounts,
 amount INTEGER NOT NULL CHECK(amount>0),day TEXT NOT NULL,
 category TEXT REFERENCES categories,mode TEXT CHECK(mode IN ('cash','card','bank','wallet')),note TEXT,
 CHECK(src IS NOT dst),CHECK((kind='transfer')=(src IS NOT NULL AND dst IS NOT NULL)),
 CHECK(kind!='expense' OR src IS NOT NULL), CHECK(kind!='income' OR dst IS NOT NULL)
) STRICT;
CREATE INDEX outgoing ON transactions(src,day);
CREATE INDEX incoming ON transactions(dst,day);
CREATE VIEW balances AS SELECT a.id,coalesce(sum(CASE WHEN a.id=t.src THEN -amount ELSE amount END),0) balance
 FROM accounts a LEFT JOIN transactions t ON a.id=t.src OR a.id=t.dst GROUP BY a.id;
CREATE TABLE tags(id TEXT PRIMARY KEY,name TEXT NOT NULL UNIQUE) STRICT;
CREATE TABLE tagged(tx TEXT REFERENCES transactions,tag TEXT REFERENCES tags,PRIMARY KEY(tx,tag)) STRICT;
CREATE TABLE people(id TEXT PRIMARY KEY,name TEXT NOT NULL,alias TEXT) STRICT;
CREATE TABLE person_entries(tx TEXT PRIMARY KEY REFERENCES transactions,person TEXT NOT NULL REFERENCES people,
 action TEXT NOT NULL CHECK(action IN ('lent','borrowed','received','returned'))) STRICT;
CREATE VIEW net AS SELECT person,sum(CASE WHEN src IS NULL THEN -amount ELSE amount END) owed_to_me
 FROM person_entries JOIN transactions ON tx=id GROUP BY person;
CREATE TABLE bills(id TEXT PRIMARY KEY,name TEXT NOT NULL,category TEXT REFERENCES categories,
 basis TEXT NOT NULL CHECK(basis IN ('fixed','variable','unit','meter')),anchor TEXT NOT NULL,
 cadence TEXT NOT NULL,estimate INTEGER,unit TEXT,rate_decimal TEXT,auto_log INTEGER DEFAULT 0) STRICT;
CREATE TABLE stopped_bills(bill TEXT PRIMARY KEY REFERENCES bills) STRICT;
CREATE TABLE cycles(id TEXT PRIMARY KEY,bill TEXT NOT NULL REFERENCES bills,period_start TEXT NOT NULL,
 due TEXT NOT NULL,actual INTEGER CHECK(actual>=0),paid_at TEXT,expense TEXT UNIQUE REFERENCES transactions,
 UNIQUE(bill,period_start),CHECK(paid_at IS NULL OR actual IS NOT NULL),CHECK(expense IS NULL OR paid_at IS NOT NULL)) STRICT;
CREATE INDEX upcoming ON cycles(due) WHERE paid_at IS NULL;
CREATE TABLE usage(id TEXT PRIMARY KEY,cycle TEXT NOT NULL REFERENCES cycles,day TEXT NOT NULL,
 quantity_decimal TEXT NOT NULL,rate_decimal TEXT NOT NULL,reading_decimal TEXT) STRICT;
CREATE TABLE debts(id TEXT PRIMARY KEY,lender TEXT NOT NULL,principal INTEGER NOT NULL CHECK(principal>0),start TEXT NOT NULL) STRICT;
CREATE TABLE installments(id TEXT PRIMARY KEY,debt TEXT NOT NULL REFERENCES debts,due TEXT NOT NULL,expected INTEGER NOT NULL) STRICT;
CREATE TABLE repayments(tx TEXT PRIMARY KEY REFERENCES transactions,installment TEXT NOT NULL REFERENCES installments,
 principal INTEGER NOT NULL CHECK(principal>=0),interest INTEGER NOT NULL CHECK(interest>=0)) STRICT;
CREATE TABLE holdings(id TEXT PRIMARY KEY,name TEXT NOT NULL,kind TEXT NOT NULL,invested INTEGER NOT NULL CHECK(invested>=0)) STRICT;
CREATE TABLE valuations(holding TEXT REFERENCES holdings,as_of TEXT,value INTEGER NOT NULL,PRIMARY KEY(holding,as_of)) STRICT;
CREATE TABLE challenges(id TEXT PRIMARY KEY,started TEXT NOT NULL,mode TEXT NOT NULL CHECK(mode IN ('sequence','any')),wallet TEXT REFERENCES accounts) STRICT;
CREATE TABLE marks(challenge TEXT REFERENCES challenges,n INTEGER CHECK(n BETWEEN 1 AND 365),saved_on TEXT NOT NULL,
 wallet TEXT REFERENCES accounts,PRIMARY KEY(challenge,n)) STRICT;
CREATE TRIGGER in_order BEFORE INSERT ON marks WHEN
 (SELECT mode FROM challenges WHERE id=new.challenge)='sequence' AND
 (SELECT count(*) FROM marks WHERE challenge=new.challenge AND n<new.n)!=new.n-1
 BEGIN SELECT RAISE(ABORT,'fill earlier days'); END;
CREATE VIEW progress AS SELECT c.id,count(n) completed,100.0*count(n)/365 percent,
 coalesce(sum(n),0) saved_units,66795-coalesce(sum(n),0) remaining_units
 FROM challenges c LEFT JOIN marks m ON c.id=m.challenge GROUP BY c.id;
CREATE TABLE reminders(id INTEGER PRIMARY KEY,challenge TEXT REFERENCES challenges,cycle TEXT REFERENCES cycles,
 person TEXT REFERENCES people,installment TEXT REFERENCES installments,local_time TEXT NOT NULL,zone TEXT NOT NULL,
 CHECK((challenge IS NOT NULL)+(cycle IS NOT NULL)+(person IS NOT NULL)+(installment IS NOT NULL)=1)) STRICT;
