from tests.native_extension import _codec


def decompress_text(data: bytes) -> str:
    return _codec.decompress(data).decode("utf-8")
