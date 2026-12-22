# SAiDesk-Remote Support

หน้าเว็บจัดการเซิร์ฟเวอร์ SAiDesk-Remote ของ บริษัท สมาร์ท ออล อินทิเกรชั่น เทคโนโลยี จำกัด

- แดชบอร์ด: อุปกรณ์ทั้งหมด, ออนไลน์ตอนนี้, กำลังรีโมทอยู่, การเชื่อมต่อวันนี้, ID ที่ถูกบล็อก (รีเฟรชทุก 15 วินาที)
- เครื่องลูกข่าย: รายการเครื่อง, ปุ่ม "รีโมท" เปิดแอป SAiDesk-Remote / SM-Support, รีโมทผ่านเว็บ, บล็อก/ปลดบล็อก
- บล็อก ID: ID ที่บล็อกจะลงทะเบียนกับเซิร์ฟเวอร์ไม่ได้และไม่มีใครเชื่อมต่อเข้าได้ (เก็บใน /var/lib/rustdesk-server/id_blocklist.txt)
- ประวัติการเชื่อมต่อ, ประวัติโอนไฟล์, ประวัติเข้าสู่ระบบ, ผู้ใช้, สมุดที่อยู่, ควบคุมเซิร์ฟเวอร์

ส่วนประกอบ: rustdesk-api (lejianwen, MIT) + หน้าเว็บที่ปรับแบรนด์ + hbbs 1.1.16 ที่เพิ่มคำสั่ง `idb` (id-blocker)

## ติดตั้ง
```
sudo ./install.sh api        # เว็บ + API บนพอร์ต 21114 (systemd: saidesk-api)
sudo ./install.sh firewall   # เปิด 21114/tcp ใน ufw (และ forward พอร์ตนี้ที่เราเตอร์)
sudo ./install.sh hbbs       # เปลี่ยน hbbs เป็นรุ่นที่บล็อก ID ได้ (สำรองตัวเดิมไว้)
sudo ./install.sh rollback-hbbs  # กลับไปใช้ hbbs ตัวเดิม
```
เข้าใช้งาน: http://support.smartallit.com:21114/_admin/  (user: admin, รหัสผ่านแสดงตอนติดตั้งครั้งแรก เปลี่ยนทันทีหลังเข้าระบบ)

ตั้งค่า: /opt/saidesk-support/conf/config.yaml  ฐานข้อมูล: /opt/saidesk-support/data/rustdeskapi.db
