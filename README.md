# FPGA Prime Number Checker & RAM Storage (DE0-CV)

This project implements a system on the **DE0-CV FPGA board** that allows users to write numbers into a dedicated RAM block, read them back, and check if they are prime numbers in real-time using a Finite State Machine (FSM).

## 🚀 Features
* **RAM Operation:** 128x8-bit Synchronous RAM implementation.
* **Prime Checking:** Dedicated hardware logic to verify prime numbers.
* **FSM Control:** 4-mode operation controlled via switches.
* **Interactive UI:** Uses Buttons (KEY) for control and LEDs (LEDR) for status/results.

## 🎥 Project Demo

Click the image below to watch the demo video:

[![Watch the video](https://img.youtube.com/vi/cG5goxiXA3I/0.jpg)](https://www.youtube.com/watch?v=cG5goxiXA3I)

## 🛠️ Hardware Setup
* **Board:** Terasic DE0-CV (Cyclone V)
* **Clock:** 50 MHz
* **Input:** SW[9:0], KEY0, KEY1
* **Output:** LEDR[7:0]

## 🎮 How to Use (Operation Modes)

The operation mode is selected using **SW[9:8]**:

| SW[9:8] | Mode | Description |
| :---: | :--- | :--- |
| `00` | **IDLE** | System waits. LEDs are OFF. |
| `01` | **WRITE** | Write data to RAM. <br> 1. Set data on **SW[7:0]**. <br> 2. Press **KEY1** to save data to current address. |
| `10` | **RESET** | Clears the entire RAM (sets all cells to 0). |
| `11` | **READ/CHECK** | Read from RAM and check primality. <br> 1. Press **KEY0** to read next address. <br> 2. **Result:** <br> - **LEDR = 0xFF (All ON):** Number is Prime. <br> - **LEDR = 0x07 (Lower 3 ON):** Number is NOT Prime. |

## 📂 File Structure
* `prime_top_de0_cv.v`: Top-level module containing the FSM and I/O logic.
* `ram_128x8_writable.v`: 128-byte RAM memory block.
* `prime_number_checker.v`: Logic module for primality testing.
* `prime_tb.v`: Verilog testbench for simulation.

## 📊 Simulation
The project includes a testbench (`prime_tb.v`) covering:
1. RAM Reset verification.
2. Writing specific numbers (7, 10, 13) to memory.
3. Reading back and verifying LED outputs (Prime vs Non-Prime).

---
**Author:** [İslam Burak Aydın]