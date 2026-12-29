"""python3 tests/test_bajar_csv.py · Sin red: con la cuenta el token va sólo a Google; sin archivo se usa el enlace; la pantalla de login no es una planilla."""
import io, json, os, sys, tempfile, types
sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
import build

build.BASE = tempfile.mkdtemp()
pedidos, tipo = [], ["text/csv"]


def urlopen(req, datos=None, timeout=None):
    if isinstance(req, str):
        return io.BytesIO(json.dumps({"access_token": "tok-1"}).encode())
    pedidos.append(req)
    r = io.BytesIO("a,ñ".encode())
    r.headers = {"content-type": tipo[0]}
    return r


build.urllib.request.urlopen = urlopen
build.SA_FILE = "/no/existe"
assert build.bajar_csv() == "a,ñ" and not pedidos[-1].has_header("Authorization")

build.SA_FILE = os.path.join(build.BASE, "sa.json")
json.dump({"client_email": "x@y", "private_key": "k"}, open(build.SA_FILE, "w"))
dicho = {}
sys.modules["jwt"] = types.SimpleNamespace(encode=lambda c, k, algorithm: dicho.update(c) or "firma")
assert build.bajar_csv() == "a,ñ"
assert pedidos[-1].unredirected_hdrs.get("Authorization") == "Bearer tok-1" and "Authorization" not in pedidos[-1].headers
assert dicho["scope"].endswith("/drive.readonly")

tipo[0] = "text/html; charset=utf-8"
try:
    build.bajar_csv()
    raise AssertionError("aceptó la pantalla de login")
except SystemExit as e:
    assert "login" in str(e)
assert open(os.path.join(build.BASE, "mayorista.csv"), "rb").read() == "a,ñ".encode(), "no pisa la copia"
print("bien")
