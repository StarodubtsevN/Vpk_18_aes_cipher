# «AES-128 encryption IP core на SystemVerilog для Cyclone IV E (DE2-115)».

 ### Что реализовано. 
 
Шифрование AES-128, потоковый конвейер (10 раундов, латентность 40 тактов), RAM 128×128, FIFO 128×128, регистры по Avalon-MM.

---

### Архитектура. 

![alt text](/plis/plis_sheme_doble_done.png)

---

### Карта регистров AES-128

**Базовый адрес:** `0x0`  
**Смещение:** `0x0`  
**Размер:** `0x50`  
**Описание:** Регистры IP-блока шифрования AES-128

| Смещение | Идентификатор | Название |
|----------|---------------|----------|
| 0x00 | VERSION | Версия |
| 0x04 | SOFT_RESET | Регистр сброса |
| 0x08 | CONTROL | Регистр управления |
| 0x0C | STATUS | Регистр статуса |
| 0x10 | ERROR | Регистр флагов ошибок |
| 0x14 | — | — |
| 0x20 | KEY0 | Слово ключа |
| 0x24 | KEY1 | Слово ключа |
| 0x28 | KEY2 | Слово ключа |
| 0x2C | KEY3 | Слово ключа |
| 0x30 | TEXT0 | Слово входного текста |
| 0x34 | TEXT1 | Слово входного текста |
| 0x38 | TEXT2 | Слово входного текста |
| 0x3C | TEXT3 | Слово входного текста |
| 0x40 | RESULT0 | Слово результата |
| 0x44 | RESULT1 | Слово результата |
| 0x48 | RESULT2 | Слово результата |
| 0x4C | RESULT3 | Слово результата |

---

 ### Как пользоваться блоком.
 
  Порядок: записать ключ, KEY_LOAD, записать данные в RAM, START, дождаться FULL, прочитать FIFO по 4×32 бита.

---

  ### Структура репозитория. 

  ```bash
├── add_round_key.sv
├── aes_cipher.sv
├── aes_core.sdc
├── aes_core.sv
├── aes_ctrl.sv
├── aes_last_round.sv
├── aes_ref.py
├── aes_regs_wrapper.sv
├── aes_regs.rdl
├── aes_round.sv
├── aes_top.sv
├── avalon_mm_intf.sv
├── fifo_fwft.sv
├── gen_memfile.py
├── generate.py
├── key_schedule.sv
├── mix_column.sv
├── mix_columns.sv
├── out_dir_regs
│   ├── aes_regs_pkg.sv
│   └── aes_regs.sv
├── out_html
│   ├── index.html
├── pipe_reg.sv
├── ram.sv
├── round_key_mem.sv
├── round_key_regs.sv
├── RUN_SIM
│   ├── expected.dat
│   ├── memfile.dat
├── rundo
│   ├── run_tb_aes_top.do
│   └── run.do
├── sbox.sv
├── shift_rows.sv
├── sub_bytes.sv
├── tb_aes_core.sv
├── tb_aes_top.sv
└── valid_delay.sv
  ```

---

### Как запустить симуляцию. 

1. Генерация файлов `memfile.dat`,`expected.dat`
```python
python3 gen_memfile.py
```
2. Проверка в ModelSim
- Проверка Ip-блока 

```
source run.do
```
- Проверка всего проекта

```
source run_tb_aes_top.do
```
---

### Результаты

---

Отчет компиляции
![alt text](png/компиляция.png)

---

Floorplan
![alt text](png/floorplan.png)

---

Проверки в модел сим (вывод Transcript)
```
# --- FIPS-197 C.1 ---
#   Key[ 0] = 000102030405060708090a0b0c0d0e0f
#   Key[ 1] = d6aa74fdd2af72fadaa678f1d6ab76fe
#   Key[ 2] = b692cf0b643dbdf1be9bc5006830b3fe
#   Key[ 3] = b6ff744ed2c2c9bf6c590cbf0469bf41
#   Key[ 4] = 47f7f7bc95353e03f96c32bcfd058dfd
#   Key[ 5] = 3caaa3e8a99f9deb50f3af57adf622aa
#   Key[ 6] = 5e390f7df7a69296a7553dc10aa31f6b
#   Key[ 7] = 14f9701ae35fe28c440adf4d4ea9c026
#   Key[ 8] = 47438735a41c65b9e016baf4aebf7ad2
#   Key[ 9] = 549932d1f08557681093ed9cbe2c974e
#   Key[10] = 13111d7fe3944a17f307a78b4d2b30c5
# Key[10] OK: 13111d7fe3944a17f307a78b4d2b30c5
#   after round  0 = 00102030405060708090a0b0c0d0e0f0  (plaintext ^ Key[0])
#   after round  1 = 89d810e8855ace682d1843d8cb128fe4
#   after round  2 = 4915598f55e5d7a0daca94fa1f0a63f7
#   after round  3 = fa636a2825b339c940668a3157244d17
#   after round  4 = 247240236966b3fa6ed2753288425b6c
#   after round  5 = c81677bc9b7ac93b25027992b0261996
#   after round  6 = c62fe109f75eedc3cc79395d84f9cf5d
#   after round  7 = d1876c0f79c4300ab45594add66ff41f
#   after round  8 = fde3bad205e5d0d73547964ef1fe37f1
#   after round  9 = bd6e7c3df2b5779e0b61216e8b10b689
#   after round 10 = 69c4e0d86a7b0430d8cdb78070b4c55a
# Ciphertext OK: 69c4e0d86a7b0430d8cdb78070b4c55a
# --- FIPS-197 B ---
#   Key[ 0] = 2b7e151628aed2a6abf7158809cf4f3c
#   Key[ 1] = a0fafe1788542cb123a339392a6c7605
#   Key[ 2] = f2c295f27a96b9435935807a7359f67f
#   Key[ 3] = 3d80477d4716fe3e1e237e446d7a883b
#   Key[ 4] = ef44a541a8525b7fb671253bdb0bad00
#   Key[ 5] = d4d1c6f87c839d87caf2b8bc11f915bc
#   Key[ 6] = 6d88a37a110b3efddbf98641ca0093fd
#   Key[ 7] = 4e54f70e5f5fc9f384a64fb24ea6dc4f
#   Key[ 8] = ead27321b58dbad2312bf5607f8d292f
#   Key[ 9] = ac7766f319fadc2128d12941575c006e
#   Key[10] = d014f9a8c9ee2589e13f0cc8b6630ca6
# Key[10] OK: d014f9a8c9ee2589e13f0cc8b6630ca6
#   after round  0 = 193de3bea0f4e22b9ac68d2ae9f84808  (plaintext ^ Key[0])
#   after round  1 = a49c7ff2689f352b6b5bea43026a5049
#   after round  2 = aa8f5f0361dde3ef82d24ad26832469a
#   after round  3 = 486c4eee671d9d0d4de3b138d65f58e7
#   after round  4 = e0927fe8c86363c0d9b1355085b8be01
#   after round  5 = f1006f55c1924cef7cc88b325db5d50c
#   after round  6 = 260e2e173d41b77de86472a9fdd28b25
#   after round  7 = 5a4142b11949dc1fa3e019657a8c040c
#   after round  8 = ea835cf00445332d655d98ad8596b0c5
#   after round  9 = eb40f21e592e38848ba113e71bc342d2
#   after round 10 = 3925841d02dc09fbdc118597196a0b32
# Ciphertext OK: 3925841d02dc09fbdc118597196a0b32
# ALL TESTS PASSED


# [INFO] ===== tb_aes_top: aes_top check (register map v2, Avalon-MM) =====
# [INFO] clock 20 ns, RAM = FIFO = 128 words x 128 bit
# [INFO] key = 000102030405060708090a0b0c0d0e0f
# [TEST] T0: hardware reset, VERSION
# [BUS ] cyc=15 RD 0x00 => 0x00020000
# [CHK ] PASS  T0 VERSION = 0x00020000
# [TEST] T1: software init: SOFT_RESET 1 -> 0, clear ERROR
# [BUS ] cyc=17 WR 0x04 <= 0x00000001
# [BUS ] cyc=22 WR 0x04 <= 0x00000000
# [BUS ] cyc=27 WR 0x10 <= 0x0000001f
# [BUS ] cyc=31 RD 0x10 => 0x00000000
# [CHK ] PASS  T1 ERROR after clear = 0x00000000
# [BUS ] cyc=33 RD 0x0c => 0x00000010
# [CHK ] PASS  T1 STATUS after init (FIFO_EMPTY only) = 0x00000010
# [TEST] T2: key load
# [BUS ] cyc=35 WR 0x20 <= 0x0c0d0e0f
# [BUS ] cyc=36 WR 0x24 <= 0x08090a0b
# [BUS ] cyc=37 WR 0x28 <= 0x04050607
# [BUS ] cyc=38 WR 0x2c <= 0x00010203
# [BUS ] cyc=39 WR 0x08 <= 0x00000002
# [POLL] (STATUS & 0x00000003) == 0x00000001               met: polls 21, cycles 42, STATUS=0x00000015
# [CHK ] PASS  T2 READY=1 and BUSY=0 reached
# [BUS ] cyc=85 RD 0x0c => 0x00000015
# [CHK ] PASS  T2 STATUS after key load = 0x00000015
# [TEST] T3: write 128 words into RAM through DATA_IN
# [BUS ] cyc=599 RD 0x10 => 0x00000000
# [CHK ] PASS  T3 ERROR after RAM fill = 0x00000000
# [BUS ] cyc=601 RD 0x0c => 0x00000015
# [CHK ] PASS  T3 STATUS after RAM fill = 0x00000015
# [TEST] T4: START, wait for FULL
# [BUS ] cyc=603 WR 0x08 <= 0x00000001
# [POLL] (STATUS & 0x00000022) == 0x00000020               met: polls 85, cycles 170, STATUS=0x00000025
# [CHK ] PASS  T4 FULL=1 and BUSY=0 reached
# [BUS ] cyc=777 RD 0x0c => 0x00000025
# [CHK ] PASS  T4 STATUS: result is in FIFO = 0x00000025
# [MEAS] cmd_start pulse        : cyc 603
# [MEAS] first cipher_valid     : 42 cycles after START (expected about 128+...; latency 40 after first RAM word)
# [MEAS] last  cipher_valid     : 169 cycles after START
# [MEAS] FIFO full (FULL=1)     : 170 cycles after START
# [MEAS] words written to FIFO  : 128 (expected 128)
# [CHK ] PASS  MEAS FIFO write count = 0x00000080
# [CHK ] PASS  MEAS last cipher_valid -> FULL (cycles) = 0x00000001
# [TEST] T5: START while FIFO is full (FIFO_OVERFLOW)
# [BUS ] cyc=779 WR 0x08 <= 0x00000001
# [BUS ] cyc=786 RD 0x10 => 0x00000010
# [CHK ] PASS  T5 ERROR: only FIFO_OVERFLOW = 0x00000010
# [BUS ] cyc=788 RD 0x0c => 0x0000002d
# [CHK ] PASS  T5 ERR_ANY=1, FULL=1, device not busy
# [BUS ] cyc=790 WR 0x10 <= 0x00000010
# [BUS ] cyc=794 RD 0x10 => 0x00000000
# [CHK ] PASS  T5 ERROR after clear = 0x00000000
# [TEST] T6: read 128 words from DATA_OUT
# [CHK ] PASS  T6 first pass: 128 words match expected.dat
# [BUS ] cyc=1820 RD 0x0c => 0x00000015
# [CHK ] PASS  T6 STATUS after reading everything = 0x00000015
# [BUS ] cyc=1822 RD 0x10 => 0x00000000
# [CHK ] PASS  T6 ERROR after reading = 0x00000000
# [TEST] T7: read DATA_OUT with empty FIFO (EMPTY_FIFO)
# [BUS ] cyc=1824 RD 0x40 => 0x70b4c55a
# [BUS ] cyc=1828 RD 0x10 => 0x00000008
# [CHK ] PASS  T7 ERROR: only EMPTY_FIFO = 0x00000008
# [BUS ] cyc=1830 WR 0x10 <= 0x00000008
# [TEST] T8: soft reset, START without key (KEY_NOT_LOADED)
# [BUS ] cyc=1834 WR 0x04 <= 0x00000001
# [BUS ] cyc=1839 WR 0x04 <= 0x00000000
# [BUS ] cyc=1844 RD 0x0c => 0x00000010
# [CHK ] PASS  T8 STATUS after SOFT_RESET: key cleared = 0x00000010
# [BUS ] cyc=1846 WR 0x08 <= 0x00000001
# [BUS ] cyc=1853 RD 0x10 => 0x00000002
# [CHK ] PASS  T8 ERROR: only KEY_NOT_LOADED = 0x00000002
# [BUS ] cyc=1855 WR 0x10 <= 0x0000001f
# [TEST] T9: KEY write during key schedule (WRITE_WHILE_BUSY)
# [BUS ] cyc=1859 WR 0x20 <= 0x0c0d0e0f
# [BUS ] cyc=1860 WR 0x24 <= 0x08090a0b
# [BUS ] cyc=1861 WR 0x28 <= 0x04050607
# [BUS ] cyc=1862 WR 0x2c <= 0x00010203
# [BUS ] cyc=1863 WR 0x08 <= 0x00000002
# [BUS ] cyc=1868 WR 0x20 <= 0x0c0d0e0f
# [BUS ] cyc=1872 RD 0x10 => 0x00000004
# [CHK ] PASS  T9 ERROR: only WRITE_WHILE_BUSY = 0x00000004
# [POLL] (STATUS & 0x00000003) == 0x00000001               met: polls 17, cycles 34, STATUS=0x0000001d
# [CHK ] PASS  T9 key schedule completed
# [BUS ] cyc=1908 WR 0x10 <= 0x0000001f
# [TEST] T10: second pass (RAM keeps data after soft reset)
# [BUS ] cyc=1912 WR 0x08 <= 0x00000001
# [POLL] (STATUS & 0x00000022) == 0x00000020               met: polls 85, cycles 170, STATUS=0x00000025
# [CHK ] PASS  T10 FULL=1 reached
# [MEAS] cmd_start pulse        : cyc 1912
# [MEAS] first cipher_valid     : 42 cycles after START (expected about 128+...; latency 40 after first RAM word)
# [MEAS] last  cipher_valid     : 169 cycles after START
# [MEAS] FIFO full (FULL=1)     : 170 cycles after START
# [MEAS] words written to FIFO  : 128 (expected 128)
# [CHK ] PASS  MEAS FIFO write count = 0x00000080
# [CHK ] PASS  MEAS last cipher_valid -> FULL (cycles) = 0x00000001
# [CHK ] PASS  T10 second pass: 128 words match expected.dat
# [BUS ] cyc=3110 RD 0x10 => 0x00000000
# [CHK ] PASS  T10 ERROR at the end = 0x00000000
# [SUM ] ============================================================
# [SUM ] checks PASS=27  FAIL=0  bus errors=0
# [SUM ] RESULT: PASS
# [SUM ] Send the WHOLE log (console or the transcript file).
```

---

# Проверка работы вычислительного блока на плате DE2-115

![alt text](png/floorpaln_nios.png)

![alt text](png/pin_planer_115.png)

![alt text](png/w_d_working.png)

![alt text](png/all_working.png)

Выше представлены изображения floorplan, Pin Planer, окно из NIOS II при дебаге и посылке векторов, описанных ниже, также изображен рисунок, на котором изображена временная диаграмма работы в ModelSim. Рисунки подтверждают факт правильного шифрования и работы блока как на плате, так и локально.

```
1. Служебные регистры

• Версия IP (VERSION): 0x00020000 (131072)
• Проверка записи/чтения (SOFT_RESET): 0x00000001 (1)

2. Ключ шифрования (128 бит)

• Полный 128-битный ключ (HEX): 2b7e151628aed2a6abf7158809cf4f3c
• По 32-битным словам:
	• key: 0x09cf4f3c (164581180)
	• key: 0xabf71588 (2885096840)
	• key: 0x28aed2a6 (682545830)
	• key: 0x2b7e1516 (729683222)

3. Входная посылка — открытый текст (128 бит)

• Полный 128-битный блок (HEX): 3243f6a8885a308d313198a2e0370734
• По 32-битным словам:
	• data_in: 0xe0370734 (3761702708)
	• data_in: 0x313198a2 (825333922)
	• data_in: 0x885a308d (2287612045)
	• data_in: 0x3243f6a8 (843314856)

4. Выходной результат — шифртекст (128 бит)

• Полный 128-битный шифртекст (HEX): 3925841d02dc09fbdc118597196a0b32
• По 32-битным словам:
	• data_out: 0x196a0b32 (426380082)
	• data_out: 0xdc118597 (3692135831)
	• data_out: 0x02dc09fb (47974907)
	• data_out: 0x3925841d (958759965)
```

