# Makes locked.pdf: a one-page PDF locked with the user password "secret"
# (standard security handler, revision 2, RC4 40-bit). Standard library
# only, so it runs on any PC: python -I make_locked_pdf.py
import hashlib, os

PAD = bytes.fromhex('28BF4E5E4E758A4164004E56FFFA01082E2E00B6D0683E802F0CA9FE6453697A')

def rc4(key, data):
    s = list(range(256)); j = 0
    for i in range(256):
        j = (j + s[i] + key[i % len(key)]) % 256; s[i], s[j] = s[j], s[i]
    out = bytearray(); i = j = 0
    for b in data:
        i = (i + 1) % 256; j = (j + s[i]) % 256; s[i], s[j] = s[j], s[i]
        out.append(b ^ s[(s[i] + s[j]) % 256])
    return bytes(out)

def padded(pw): return (pw.encode('latin-1') + PAD)[:32]

user, owner, perms = 'secret', 'owner', -44
file_id = bytes.fromhex('5368726176796120746573742066696c')
o = rc4(hashlib.md5(padded(owner)).digest()[:5], padded(user))
key = hashlib.md5(padded(user) + o + perms.to_bytes(4, 'little', signed=True)
                  + file_id).digest()[:5]
u = rc4(key, PAD)

def obj_key(num): return hashlib.md5(key + num.to_bytes(3, 'little') + b'\0\0').digest()[:10]

content = rc4(obj_key(4), b'BT /F1 24 Tf 72 720 Td (Locked) Tj ET')
objs = [
    b'<< /Type /Catalog /Pages 2 0 R >>',
    b'<< /Type /Pages /Kids [3 0 R] /Count 1 >>',
    b'<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R '
    b'/Resources << /Font << /F1 << /Type /Font /Subtype /Type1 /BaseFont /Helvetica >> >> >> >>',
    b'<< /Length %d >>\nstream\n' % len(content) + content + b'\nendstream',
    b'<< /Filter /Standard /V 1 /R 2 /O <' + o.hex().encode() + b'> /U <'
    + u.hex().encode() + b'> /P %d >>' % perms,
]
out = bytearray(b'%PDF-1.4\n')
offsets = []
for n, body in enumerate(objs, 1):
    offsets.append(len(out)); out += b'%d 0 obj\n' % n + body + b'\nendobj\n'
xref = len(out)
out += b'xref\n0 %d\n0000000000 65535 f \n' % (len(objs) + 1)
for off in offsets: out += b'%010d 00000 n \n' % off
out += (b'trailer\n<< /Size %d /Root 1 0 R /Encrypt 5 0 R /ID [<%s> <%s>] >>\n'
        % (len(objs) + 1, file_id.hex().encode(), file_id.hex().encode()))
out += b'startxref\n%d\n%%%%EOF\n' % xref
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'locked.pdf'), 'wb') as f:
    f.write(out)
