import sqlite3
from pathlib import Path
db = sqlite3.connect(':memory:')
db.executescript(Path('schema.sql').read_text())
q = db.execute
def reject(sql):
    try: q(sql)
    except sqlite3.IntegrityError: return
    raise AssertionError(sql)
q("insert into settings values(1,'test','JPY',0,'2027-01-01','Asia/Tokyo',0)")
reject("update settings set currency='USD'")
reject("update settings set digits=2")
reject("delete from settings")
reject("replace into settings select * from settings")
q("insert into challenges values('a','2027-01-01','sequence',null)")
mark = "insert into marks values('a',?,'2027-01-01',null)"
reject(mark.replace('?', '2'))
db.executemany(mark,[(i,) for i in range(1,366)])
assert q('select * from progress').fetchone()==('a',365,100,66795,0)
q("update challenges set mode='any'")
for n in (0,240,366): reject(mark.replace('?',str(n)))
q("insert into accounts(id,name,kind) values('a','Cash','cash'),('b','Bank','bank')")
q("insert into transactions(id,kind,src,dst,amount,day) values('1','transfer','b','a',100,'2027-01-01'),('2','person','a',null,34,'2027-01-01'),('3','person',null,'a',10,'2027-01-02')")
q("insert into people values('r','Rohan',null)")
q("insert into person_entries values('2','r','lent'),('3','r','received')")
assert dict(q('select * from net'))=={'r':24}
assert dict(q('select * from balances'))=={'a':76,'b':-100}
q("insert into bills(id,name,basis,anchor,cadence) values('x','Rent','fixed','2027-01-01','monthly')")
q("insert into cycles(id,bill,period_start,due) values('1','x','2027-01-01','2027-01-05')")
reject("insert into cycles(id,bill,period_start,due) values('2','x','2027-01-01','2027-01-05')")
assert not q('pragma foreign_key_check').fetchall()
print('Ledger checks passed')
