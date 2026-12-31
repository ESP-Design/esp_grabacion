import argparse
import csv
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

# Archivos que se distribuyen con el script (dentro de grabar.exe cuando está empaquetado)
bundle_dir = Path(getattr(sys, "_MEIPASS", Path(__file__).parent))

SUPPORT_FILES = ["bootloader.bin", "partitions.bin", "boot_app0.bin", "ids.csv"]

ESP32 = ['CXDA-0401', 'DXT-2140', 'DXT-2141H', 'Term-2408', 'CXM-2560', 'THW-0404', 'TXRW-2560', 'TXRW-4133']

#ESP8266
BAUD = 115200


def run_tool(tool, *args):
    """Ejecuta esptool o el generador NVS en otro proceso, sin depender de un Python instalado.

    Al ser otro proceso, Windows libera el puerto serie cuando termina.
    Devuelve (ok, salida).
    """
    this = [sys.executable] if getattr(sys, "frozen", False) else [sys.executable, __file__]
    result = subprocess.run(
        [*this, tool, *map(str, args)],
        stdin=subprocess.DEVNULL,
        stdout=subprocess.PIPE,
        stderr=subprocess.STDOUT,
        creationflags=subprocess.CREATE_NO_WINDOW,
    )
    return result.returncode == 0, result.stdout.decode("utf-8", errors="replace")


def copy_support_files(data_dir):
    data_dir.mkdir(parents=True, exist_ok=True)
    for name in SUPPORT_FILES:
        target = data_dir / name
        if not target.exists():
            partial = data_dir / f"{name}.{os.getpid()}.part"
            shutil.copyfile(bundle_dir / name, partial)
            try:
                os.replace(partial, target)
            except PermissionError:  # otra ventana lo está copiando o usando
                partial.unlink(missing_ok=True)
                if not target.exists():
                    raise


def send_id(port, new_id, wait_response=3.0):
    import serial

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

        return data.decode("utf-8", errors="replace").strip()
    finally:
        ser.close()


def flash_esp8266(data_dir, mod, port, new_id):
    ok, output = run_tool("--esptool", "--chip", "esp8266", "--port", port,
                          "write-flash", "0x00000", data_dir / mod / "firmware.bin")
    if not ok:
        return output

    time.sleep(4)  # tiempo para que el ESP arranque en modo configuración
    try:
        response = send_id(port, new_id)
    except OSError as e:  # incluye serial.SerialException
        return f"No se pudo enviar el ID: {e}"
    return None if response else "El equipo no respondió al enviarle el ID"


def flash_esp32(data_dir, mod, port, new_id):
    # Un archivo por puerto: dos ventanas grabando a la vez no deben mezclar sus IDs
    ids_file = data_dir / f"new_ids_{port}.csv"
    nvs_file = data_dir / f"nvs_{port}.bin"

    with open(data_dir / "ids.csv", newline="") as f:
        rows = list(csv.reader(f))
    rows[2][rows[0].index("value")] = new_id  # fila 0: encabezado, 1: namespace, 2: id
    with open(ids_file, "w", newline="") as f:
        csv.writer(f, lineterminator="\n").writerows(rows)

    ok, output = run_tool("--nvs", "--input", ids_file,
                          "--output", nvs_file, "--size", "0x5000")
    if not ok:
        return output

    ok, output = run_tool("--esptool", "--chip", "esp32", "--port", port, "--baud", "921600",
                          "write-flash",
                          "0x1000", data_dir / "bootloader.bin",
                          "0x8000", data_dir / "partitions.bin",
                          "0x9000", nvs_file,
                          "0xe000", data_dir / "boot_app0.bin",
                          "0x10000", data_dir / mod / "firmware.bin")
    return None if ok else output


def main():
    """Graba un equipo. Termina con código 0, o con 1 y el error en la salida."""
    parser = argparse.ArgumentParser()
    parser.add_argument("modelo", type=str)
    parser.add_argument("id", type=int)
    parser.add_argument("port", type=str)
    parser.add_argument("--data-dir", type=Path, required=True)
    args = parser.parse_args()

    copy_support_files(args.data_dir)

    flash = flash_esp32 if args.modelo in ESP32 else flash_esp8266
    error = flash(args.data_dir, args.modelo, args.port, f"00{args.id}")
    if error is not None:
        print("\n".join(error.strip().splitlines()[-15:]))
        sys.exit(1)


if __name__ == "__main__":
    # Por defecto Python usaría la codificación de Windows
    sys.stdout.reconfigure(encoding="utf-8")
    sys.stderr.reconfigure(encoding="utf-8")

    tool = sys.argv[1] if len(sys.argv) > 1 else None
    if tool == "--esptool":
        import esptool
        sys.argv = ["esptool", *sys.argv[2:]]
        esptool._main()
    elif tool == "--nvs":
        import nvs_partition_gen
        sys.argv = ["nvs_partition_gen", *sys.argv[2:]]
        nvs_partition_gen.main()
    else:
        main()
