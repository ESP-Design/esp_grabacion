import argparse
import pandas as pd
import subprocess
import sys
import time
import serial
from pathlib import Path


# Looks in the exact same folder as your .py script
script_dir = Path(__file__).parent

parser = argparse.ArgumentParser()

parser.add_argument("modelo", type=str)
parser.add_argument("id", type=str)
parser.add_argument("port", type=str)
parser.add_argument("cant", type=int)

esp32 = ['CXDA-0401','DXT-2140','DXT-2141','DXT-2408','CXM-2560','THW-0404','TXRW-2560','TXRW-4133']

args = parser.parse_args()

#ESP8266
BAUD = 115200

def send_id(port, new_id, wait_response=3.0):
    ser = serial.Serial()
    ser.port = port
    ser.baudrate = BAUD
    ser.timeout = 0.1
    ser.dtr = False
    ser.rts = False
    ser.open()

    try:
        time.sleep(0.5)
        ser.reset_input_buffer()          # descarta basura del arranque (74880 baud)

        cmd = f"!0401{new_id}?"
        ser.write(cmd.encode("ascii"))
        ser.flush()
        #print(f"Enviado: {cmd}")

        # Leer hasta que el ESP deje de transmitir o se acabe el tiempo
        data = b""
        deadline = time.time() + wait_response
        last_rx = None
        while time.time() < deadline:
            chunk = ser.read(ser.in_waiting or 1)
            if chunk:
                data += chunk
                last_rx = time.time()
            elif last_rx and time.time() - last_rx > 0.3:
                break

        response = data.decode("utf-8", errors="replace").strip()
        #print(f"Respuesta: {response!r}" if response else "Sin respuesta del ESP")
        return response
    finally:
        ser.close()


def g_esp8266(cant, mod, port, id):
    orig_id = id
    for i in range(cant):
        cont = input("continue?\n")
        if cont == 'exit':
                    print("exiting")
                    sys.exit(0)
        new_id = "00" + str(int(orig_id)+i)
        result = subprocess.run(["powershell", f"$null = python -m esptool --chip esp8266 --port {port} write-flash 0x00000 {script_dir}/{mod}/firmware.bin"],
                stdout=subprocess.DEVNULL,      # Discards standard output completely
                stderr=subprocess.PIPE,         # Captures errors so you can store them
                text=True,                      # Returns stderr as a string instead of bytes
                creationflags=subprocess.CREATE_NO_WINDOW)

        idRes = ''

        if result.returncode == 0:
            time.sleep(4)  # tiempo para que el ESP arranque en modo configuración
            idRes = send_id(port, new_id)

        print(result.returncode == 0 and not idRes == '')

        if result.stderr:
            print(result.stderr)
            print("???")

        if result.returncode == 0 and idRes:
            print(int(new_id))

        cont = input("continue?\n")


def g_esp32(cant, mod, port, id):
    orig_id = id
    for i in range(cant):
        new_id = "00" + str(int(orig_id)+i)
        confirm = input("continue?\n")
        if confirm == 'exit':
            print("exiting")
            sys.exit(0)
        df = pd.read_csv(f'{script_dir}/ids.csv', dtype = str)
        df.at[1, 'value'] = new_id


        df.to_csv(f"{script_dir}/new_ids.csv", index=False)


        proc1 = subprocess.run(["powershell", f"$null = python {script_dir}/nvs_partition_gen.py --input {script_dir}/new_ids.csv --output {script_dir}/nvs.bin --size 0x5000"])

        proc2 = subprocess.run(["powershell", f"$null = python -m esptool --chip esp32 --port {port} --baud 921600 write-flash 0x1000 {script_dir}/bootloader.bin 0x8000 {script_dir}/partitions.bin 0x9000 {script_dir}/nvs.bin 0xe000 {script_dir}/boot_app0.bin 0x10000 {script_dir}/{mod}/firmware.bin"], stdout=subprocess.DEVNULL,      # Discards standard output completely
            stderr=subprocess.PIPE,         # Captures errors so you can store them
            text=True,                      # Returns stderr as a string instead of bytes
            creationflags=subprocess.CREATE_NO_WINDOW)

        print(proc1.returncode == 0 and proc2.returncode == 0)

        if proc2.stderr:
            print(proc2.stderr)
            print("???")

        if proc1.returncode == 0 and proc2.returncode == 0:
            print(int(new_id))

if args.modelo in esp32:
    g_esp32(args.cant, args.modelo, args.port, args.id)
else:
    g_esp8266(args.cant, args.modelo, args.port, args.id)