import os

from flask import Flask, Response, abort, request
from minio import Minio
from minio.error import S3Error

app = Flask(__name__)
storage = Minio(
    os.environ["MINIO_ENDPOINT"],
    access_key=os.environ["MINIO_ROOT_USER"],
    secret_key=os.environ["MINIO_ROOT_PASSWORD"],
    secure=False,
)
bucket = "notes"


@app.route("/notes", methods=["POST", "GET"])
def notes():
    name = request.args.get("name", "")
    if not name or name in (".", "..") or "/" in name or "\\" in name:
        abort(400, "Укажите имя файла без пути")

    if request.method == "POST":
        if request.content_length is None:
            abort(411)
        storage.put_object(bucket, name, request.stream, request.content_length)
        return "Файл загружен\n", 201

    try:
        obj = storage.get_object(bucket, name)
    except S3Error as error:
        if error.code == "NoSuchKey":
            abort(404, "Такого конспекта нет")
        raise

    try:
        data = obj.read()
    finally:
        obj.close()
        obj.release_conn()

    return Response(data, mimetype="application/octet-stream")


if __name__ == "__main__":
    if not storage.bucket_exists(bucket):
        storage.make_bucket(bucket)
    app.run(host="0.0.0.0", port=8080)
