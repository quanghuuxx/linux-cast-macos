#!/usr/bin/env python3
"""Mock phone: streams an H.265 file over protocol version 1 (docs/PLAN.md, section 5)."""
import argparse
import re
import socket
import struct
import threading
import time

HELLO, MOUSE_MOVE, MOUSE_BUTTON, SCROLL, KEY, TEXT = 0x81, 0x82, 0x83, 0x84, 0x85, 0x86
RELEASE_ALL, REQUEST_KEYFRAME, CLIPBOARD, PING = 0x87, 0x88, 0x89, 0x8A
HELLO_ACK, VIDEO_CONFIG, VIDEO_FRAME, CLIPBOARD_TO_MAC, PONG = 0x01, 0x02, 0x03, 0x05, 0x06
CAP_CLIPBOARD = 1 << 1
START_CODE = b"\0\0\0\1"


def load_video(path):
    """Trả về (VPS+SPS+PPS, [(là khung khóa, dữ liệu Annex B)])."""
    with open(path, "rb") as file:
        data = file.read()
    marks = list(re.finditer(b"\0\0\1", data))
    ends = [mark.start() for mark in marks[1:]] + [len(data)]
    config, frames, pending = {}, [], b""
    for mark, end in zip(marks, ends):
        nal = data[mark.end():end].rstrip(b"\0")
        kind = (nal[0] >> 1) & 0x3F
        if 32 <= kind <= 34:
            config.setdefault(kind, START_CODE + nal)
        elif kind > 31:  # SEI và tương tự: đi cùng khung kế tiếp
            pending += START_CODE + nal
        elif nal[2] & 0x80:  # first_slice_segment_in_pic_flag
            frames.append((16 <= kind <= 23, pending + START_CODE + nal))
            pending = b""
        else:
            is_key, frame = frames[-1]
            frames[-1] = (is_key, frame + START_CODE + nal)
    return b"".join(config[kind] for kind in sorted(config)), frames


class Client:
    def __init__(self, sock, args, config, frames):
        self.sock, self.args, self.config, self.frames = sock, args, config, frames
        self.send_lock = threading.Lock()
        self.keyframe_requested = threading.Event()
        self.closed = threading.Event()

    def send(self, kind, payload, flags=0):
        packet = struct.pack("<BBHI", kind, flags, 0, len(payload)) + payload
        step = self.args.chunk or len(packet)
        with self.send_lock:
            for start in range(0, len(packet), step):
                self.sock.sendall(packet[start:start + step])

    def receive(self, count):
        data = b""
        while len(data) < count:
            part = self.sock.recv(count - len(data))
            if not part:
                raise ConnectionError("the app closed the connection")
            data += part
        return data

    def receive_packet(self):
        kind, _, _, length = struct.unpack("<BBHI", self.receive(8))
        return kind, self.receive(length)

    def run(self):
        kind, payload = self.receive_packet()
        magic, version, width, height, fps, bitrate, caps = struct.unpack("<4sHHHHII", payload)
        if kind != HELLO or magic != b"LCST" or version != 1:
            raise ConnectionError("invalid HELLO")
        print(f"HELLO {width}x{height} {fps} fps, {bitrate} bit/s, caps {caps}", flush=True)
        width, height = self.args.size
        self.send(HELLO_ACK, struct.pack("<HHHHB3xI", 1, width, height, self.args.fps, 1, caps & CAP_CLIPBOARD))
        self.send(VIDEO_CONFIG, self.config)
        if self.args.clipboard and caps & CAP_CLIPBOARD:
            self.send(CLIPBOARD_TO_MAC, self.args.clipboard.encode())
        threading.Thread(target=self.stream, daemon=True).start()
        while True:
            self.handle(*self.receive_packet())

    def handle(self, kind, payload):
        if kind == PING:
            if not self.args.no_pong:
                self.send(PONG, payload)
        elif kind == REQUEST_KEYFRAME:
            print("REQUEST_KEYFRAME", flush=True)
            self.keyframe_requested.set()
        elif kind == MOUSE_MOVE:
            print("MOUSE_MOVE x=%.1f y=%.1f" % struct.unpack("<ff", payload), flush=True)
        elif kind == MOUSE_BUTTON:
            print("MOUSE_BUTTON button=%d down=%d" % struct.unpack("<BB", payload), flush=True)
        elif kind == SCROLL:
            print("SCROLL dx=%.1f dy=%.1f" % struct.unpack("<ff", payload), flush=True)
        elif kind == KEY:
            print("KEY code=%d down=%d" % struct.unpack("<HB", payload), flush=True)
        elif kind == RELEASE_ALL:
            print("RELEASE_ALL", flush=True)
        elif kind in (TEXT, CLIPBOARD):
            print("TEXT" if kind == TEXT else "CLIPBOARD", repr(payload.decode()), flush=True)
        else:
            print(f"Unknown packet 0x{kind:02x}, {len(payload)} bytes", flush=True)

    def stream(self):
        args, index, sequence, start = self.args, 0, 0, time.perf_counter()
        try:
            while not self.closed.is_set():
                if self.keyframe_requested.is_set():
                    self.keyframe_requested.clear()
                    index = 0  # file mẫu thường chỉ có một khung khóa, ở đầu
                if sequence == args.stall_at:
                    print("Fault: no frames for 10 seconds", flush=True)
                    time.sleep(10)
                    start += 10
                is_key, frame = self.frames[index]
                payload = struct.pack("<QI", sequence * 1_000_000 // args.fps, sequence) + frame
                if sequence == args.disconnect_at:
                    print("Fault: disconnecting mid-frame", flush=True)
                    header = struct.pack("<BBHI", VIDEO_FRAME, int(is_key), 0, len(payload))
                    with self.send_lock:
                        self.sock.sendall(header + payload[:len(payload) // 2])
                        self.sock.shutdown(socket.SHUT_RDWR)
                    return
                if sequence == args.drop_frame:
                    print(f"Fault: dropping frame {sequence}", flush=True)
                else:
                    self.send(VIDEO_FRAME, payload, flags=int(is_key))
                index = (index + 1) % len(self.frames)
                sequence += 1
                time.sleep(max(0, start + sequence / args.fps - time.perf_counter()))
        except OSError:
            pass  # luồng đọc sẽ báo mất kết nối


def size(text):
    width, height = text.split("x")
    return int(width), int(height)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("video", help="Annex B .h265 file")
    parser.add_argument("--port", type=int, default=9999)
    parser.add_argument("--fps", type=int, default=60)
    parser.add_argument("--size", type=size, default=(1920, 1080), help="size reported in HELLO_ACK")
    parser.add_argument("--clipboard", metavar="TEXT", help="copy this text to the Mac after connecting")
    faults = parser.add_argument_group("fault injection (FRAME counts from 0 on each connection)")
    faults.add_argument("--disconnect-at", type=int, metavar="FRAME", help="disconnect halfway through this frame")
    faults.add_argument("--stall-at", type=int, metavar="FRAME", help="send no frames for 10 seconds before this one")
    faults.add_argument("--drop-frame", type=int, metavar="FRAME", help="do not send this frame")
    faults.add_argument("--chunk", type=int, metavar="BYTES", help="split every packet into small chunks")
    faults.add_argument("--no-pong", action="store_true", help="do not answer PING")
    args = parser.parse_args()

    config, frames = load_video(args.video)
    print(f"{len(frames)} frames, listening on 127.0.0.1:{args.port}", flush=True)
    with socket.socket() as server:
        server.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        server.bind(("127.0.0.1", args.port))
        server.listen(1)
        while True:
            sock, _ = server.accept()
            sock.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            client = Client(sock, args, config, frames)
            try:
                client.run()
            except (OSError, struct.error) as error:
                print(f"Connection ended: {error}", flush=True)
            finally:
                client.closed.set()
                sock.close()


if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
