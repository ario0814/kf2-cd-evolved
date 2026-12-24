# CD Evolved

[English](README.md) | [日本語](README.ja.md) | [简体中文](README.zh-CN.md) | [繁體中文](README.zh-TW.md) | [한국어](README.ko.md) | [Русский](README.ru.md) | [Português (Brasil)](README.pt-BR.md) | **ไทย**

> หน้านี้เป็นร่างจากการแปลด้วยเครื่อง ยังไม่ผ่านการตรวจโดยเจ้าของภาษา ให้ยึดฉบับภาษาอังกฤษเป็นหลัก

ม็อดเซิร์ฟเวอร์ Controlled Difficulty (CD) สำหรับ **Killing Floor 2** สานต่อความสามารถของ [CD - Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition) โดย asapi ซึ่งพัฒนาจาก [Controlled Difficulty](https://github.com/notblackout/kf2-controlled-difficulty) ต้นฉบับโดย Blackout และเพิ่มเมนูที่ใช้แทนคำสั่งแชต เครื่องมือฝึกซ้อม ตาราง Tier ของไซเคิลการเกิด สถิติละเอียด และการรองรับหลายภาษา สร้างขึ้นบนผลงานของนักพัฒนาที่สร้างและสานต่อ CD ดูที่[คำขอบคุณ](#credits)

> **สถานะ: 0.9.0 ยังไม่เผยแพร่อย่างเป็นทางการ** ใช้งานได้ในโหมดเล่นคนเดียวและบนเซิร์ฟเวอร์ทดสอบ แต่ยังไม่ได้ทดสอบกับทีมเต็ม และยังไม่ได้ลงใน Steam Workshop

![หน้าต้อนรับที่เปิดเมื่อเข้าเซิร์ฟเวอร์](docs/images/welcome.jpg)
*หน้าต้อนรับที่เปิดเมื่อเข้าเซิร์ฟเวอร์*

## สิ่งที่เพิ่มเข้ามา

**เล่นได้โดยไม่ต้องจำคำสั่ง**
- เมนู CD (`!cdm`) หน้าตั้งค่าที่อธิบายทุกการตั้งค่า (`!cdset`) และแถบคำสั่ง (`/`) ที่แนะนำคำสั่งขณะพิมพ์
- หน้าต้อนรับและคู่มือสำหรับผู้เริ่มต้นในเกม (`!cdh`) 8 ภาษา
- โปรไฟล์ห้องที่เลือกด้วยการโหวต และรหัสการตั้งค่าที่แชร์ได้ในบรรทัดเดียว

**ฝึกซ้อม**
- เมื่อทีมตายหมด โหวตเพื่อเล่นเวฟเดิมใหม่ได้ (`!cdretry`) หรือเล่นเวฟเดียวซ้ำกี่ครั้งก็ได้ (`!cdpractice`)
- HUD ฝึกซ้อมที่แสดงซอมบี้ที่ยังอยู่และกลุ่มถัดไป และสรุปความเสียหายใน 5 วินาทีสุดท้ายก่อนตาย

**รู้จักไซเคิลและการเล่นของตัวเอง**
- ทุกไซเคิลให้คะแนนด้วยเกณฑ์เดียวกัน แบ่งเป็น S ถึง D และเทียบกับ Hell on Earth ของ KF2 ได้
- หลังจบแมตช์จะแสดงความเสียหาย การจัดการซอมบี้ตัวใหญ่ การมีส่วนร่วม และตัวเลขของแต่ละเพิร์ก ดูรายละเอียดได้บนหน้าเว็บ
- กระดานผู้นำและความท้าทายประจำสัปดาห์ แมตช์ที่ใช้การเล่นใหม่ โกง ฝึกซ้อม หรือเปลี่ยนการตั้งค่ากลางแมตช์จะไม่นับอันดับ

**ดูแลเซิร์ฟเวอร์**
- หน้า WebAdmin สำหรับสถานะปัจจุบัน การตั้งค่า ไซเคิล สถิติ บันทึกแชต และตารางเวลา
- ผู้เล่นที่หลุดจะได้อาวุธและ Dosh คืนเมื่อกลับเข้ามา และช่องจะถูกเก็บไว้ให้ไม่กี่นาที
- บันทึกแชต ตัวกรองคำ การรายงาน ปิดเสียง และแบน การแปลแชตและการแจ้งเตือน Discord เป็นตัวเลือก ปิดไว้เป็นค่าเริ่มต้น

**วิธีเล่นใหม่ (รุ่นแรก ปิดไว้เป็นค่าเริ่มต้น)**
- **Labs**: Roguelite, Chaos, Boss Rush, Hardcore, Casual, Director และการผสมกัน
- **Training**: เรียกซอมบี้ที่ต้องการ เล่นฉากที่ทีมตายหมดอีกครั้ง หรือสอบรับรองเพิร์ก

แก้ปัญหาเกมเด้งในเวฟแรกหลังเปลี่ยนแผนที่ด้วย

| ตาราง Tier | สถิติ (ข้อมูลตัวอย่าง) |
|---|---|
| ![ตาราง Tier](docs/images/tierlist.jpg) | ![สถิติ (ข้อมูลตัวอย่าง)](docs/images/stats.jpg) |

## การติดตั้ง

**Steam Workshop:** ยังไม่มี เมื่อเผยแพร่แล้วจะใส่ลิงก์ไว้ที่นี่

**จากซอร์สโค้ด** (Windows ต้องมี Killing Floor 2 และ SDK):
```powershell
.\tools\Build-CD.ps1 -KF2Root "C:\Program Files (x86)\Steam\steamapps\common\killingfloor2"
```
- **เล่นคนเดียว:** รัน `tools\CDEvolved-Solo.bat -Unpublished` แล้วเลือกแผนที่ ความยาก และความยาว
- **เซิร์ฟเวอร์เฉพาะ:** สร้างแพ็กเกจด้วย `tools\Make-Dist.ps1` แล้วตั้งค่าเซิร์ฟเวอร์ด้วย `tools\New-CDServer.ps1 -ServerDir <DIR> -LocalPackage dist\package` (Windows) หรือ `tools/new-cdserver.sh --dir <DIR> --local-package dist/package` (Linux) ทุกคนที่เข้าร่วมต้องมีไฟล์ชุดเดียวกัน

โหมดเกมคือ `?Game=CDEvolved.CD_Survival` และไฟล์ตั้งค่าคือ `KFCDEvolved.ini` การตั้งค่าของ Combined Edition จะไม่ถูกนำมาใช้ ให้ใช้แทน Combined Edition ไม่ใช่ใช้พร้อมกัน

## เมื่อเข้าเกมแล้ว

| พิมพ์ | เพื่อ |
|---|---|
| `!cdm` | เปิดเมนู CD |
| `!cdh` | อ่านคู่มือสำหรับผู้เริ่มต้น |
| `!cdw` | เปิดหน้าต้อนรับอีกครั้ง |
| `!mv` | โหวตแผนที่ |
| `/` | เปิดแถบคำสั่ง |

## ภาษา
รองรับภาษาอังกฤษและภาษาญี่ปุ่น ส่วนภาษาจีนตัวย่อและตัวเต็ม เกาหลี รัสเซีย โปรตุเกส (บราซิล) และไทย เป็นร่างจากการแปลด้วยเครื่องที่ยังไม่มีเจ้าของภาษาตรวจ แจ้งแก้ไขได้ทาง Issue หรือ Pull Request

## ความเป็นส่วนตัว
จะไม่มีการส่งข้อมูลไปยังเซิร์ฟเวอร์ภายนอก เว้นแต่ผู้ดูแลจะเปิดการแปลแชต การแจ้งเตือน Discord หรือกำหนดเซิร์ฟเวอร์เก็บสถิติ ข้อมูลแมตช์เก็บเป็นไฟล์ JSON บนเซิร์ฟเวอร์

## เอกสาร
- [เอกสารอ้างอิง](docs/REFERENCE.md) (ภาษาอังกฤษ): ทุกความสามารถ คำสั่ง การตั้งค่า การบิลด์ และการแจกจ่าย
- [Features](docs/FEATURES.md), [Roadmap](docs/ROADMAP.md), [Architecture](docs/ARCHITECTURE.md), [Labs rules](docs/LABS-RULES.md) (ภาษาญี่ปุ่น)
- เครื่องมือบนเว็บ (ตาราง Tier วิเคราะห์และแก้ไขไซเคิล สถิติ รายการคำสั่ง): เปิด `page/index.html` ในเบราว์เซอร์

<a id="credits"></a>
## ขอขอบคุณนักพัฒนารุ่นก่อน
CD Evolved เกิดขึ้นได้เพราะผู้ที่สร้างและสานต่อ Controlled Difficulty มาหลายปี ขอขอบคุณนักพัฒนารุ่นก่อนทุกท่านจากใจจริง

| นักพัฒนา | ผลงาน | ลิงก์ |
|---|---|---|
| **Blackout** | **Controlled Difficulty** (2016–2018) — ต้นฉบับ | [GitHub](https://github.com/notblackout/kf2-controlled-difficulty) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=738484519) |
| **Tiger (LazyT1ger)** | **Tiger's Build** (2018) | [GitHub](https://github.com/LazyT1ger/kf2-controlled-difficulty) |
| **DarkDarkington**, Jabel | **Tiger's Build V.2** (2018) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1412883748) |
| **Akathiiro313**, Machine | **Akathiiro313's Build** (2018–2019) | [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=1455094149) |
| **Treedestroyed (HUNTER)** | **Blackout Edition** (2020), **Eternal Edition** (2018–2020) | [GitHub](https://github.com/Treedestroyed/kf2-controlled-difficulty) · [Workshop: Blackout Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=2050370803) · [Workshop: Eternal Edition](https://steamcommunity.com/sharedfiles/filedetails/?id=1554427429) |
| **asapi (Asapi1020)** | **Combined Edition** (2022–) — รากฐานของ CD Evolved | [GitHub](https://github.com/Asapi1020/CD-Combined-Edition) · [Workshop](https://steamcommunity.com/sharedfiles/filedetails/?id=2862691598) |
| **KGT (M4atrix)** | Combined Edition: คำแปลภาษาไทย | [GitHub](https://github.com/M4atrix) |
| **zeno0207** | Combined Edition: คำแปลภาษาจีน | [GitHub](https://github.com/zeno0207) |

Combined Edition ยังใช้โค้ดจากม็อดต่อไปนี้: [RPW Mod](https://github.com/Iramok/KF2mods/tree/master/RPWmod/Classes) (Iramok), [Server Extension](https://github.com/GenZmeY/KF2-Server-Extension) & [Yet Another Scoreboard](https://github.com/GenZmeY/KF2-YetAnotherScoreboard) (GenZmeY), [Unofficial Mod](https://github.com/ZeUsernameGoesHere/UnofficialMod) (ZeUsernameGoesHere).

ขอบคุณผู้เล่นในชุมชน CD ที่เขียนไซเคิลการเกิด แต่ละไซเคิลยังคงชื่อผู้แต่งไว้ รวบรวมจาก: [Combined Edition](https://github.com/Asapi1020/CD-Combined-Edition), [SpawnCycler](https://github.com/tamari92/spawncycler) (tamari92), [Graphite Edition](https://github.com/graphite1/ControlledDifficulty_Graphite-Edition) (graphite1).

## สัญญาอนุญาต
[GNU General Public License v3.0](LICENSE) เช่นเดียวกับ Combined Edition โดย CD Evolved เป็นฉบับดัดแปลงของ Combined Edition คลังโค้ดของรุ่นก่อนหน้านั้นไม่ได้ระบุสัญญาอนุญาต [NOTICE.md](NOTICE.md) แสดงผู้ถือลิขสิทธิ์ สิ่งที่เปลี่ยนแปลง และเนื้อหาของผู้อื่น

Killing Floor 2 เป็นผลงานของ Tripwire Interactive โดย CD Evolved ไม่ได้สร้าง รับรอง หรือสนับสนุนโดย Tripwire Interactive
