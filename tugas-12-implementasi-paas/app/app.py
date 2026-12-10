"""
Tugas 12 - Aplikasi Flask sederhana untuk dideploy ke platform PaaS.
"""

import os
import datetime
from flask import Flask, jsonify

app = Flask(__name__)

NAMA_KELOMPOK = os.environ.get("NAMA_KELOMPOK", "Kelompok FoodGo")


@app.route("/")
def index():
    # TODO 1: kembalikan response yang menampilkan NAMA_KELOMPOK dan
    # waktu server saat ini (datetime.datetime.now()).
    waktu_server = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    return (
        f"<h1>FoodGo PaaS Service</h1>"
        f"<p><strong>Kelompok:</strong> {NAMA_KELOMPOK}</p>"
        f"<p><strong>Waktu Server:</strong> {waktu_server}</p>"
        f"<p>Endpoint health check: <a href='/health'>/health</a></p>"
    )


@app.route("/health")
def health():
    # TODO 2: kembalikan JSON status sehat, mis. {"status": "ok", "timestamp": ...}
    return jsonify({
        "status": "ok",
        "kelompok": NAMA_KELOMPOK,
        "timestamp": datetime.datetime.now().isoformat(),
    })


if __name__ == "__main__":
    # Platform PaaS umumnya menyediakan PORT lewat environment variable.
    port = int(os.environ.get("PORT", 5000))
    app.run(host="0.0.0.0", port=port)
