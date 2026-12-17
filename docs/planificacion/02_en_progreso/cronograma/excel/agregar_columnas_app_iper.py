# Copia la Matriz IPER de San Agustín (.xlsm de esta carpeta, archivo de
# cliente fuera de git) y le agrega 2 columnas para cargarla en la app
# (V REGISTRO EN APP y W FRECUENCIA, una línea por medida) y una nota. Edita
# el XML del libro: así quedan intactos el logo, los formatos, las
# combinaciones y las otras hojas (openpyxl pierde el logo).
# Uso: python agregar_columnas_app_iper.py   (desde cualquier carpeta)
import zipfile, re, glob, os, unicodedata
from xml.sax.saxutils import escape

d = os.path.dirname(os.path.abspath(__file__))
src = glob.glob(d + "/Matriz IPER*.xlsm")[0]
dst = d + "/Matriz IPER San Agustín Según DS 44 - con columnas app.xlsx"
zin = zipfile.ZipFile(src)
files = {n: zin.read(n) for n in zin.namelist()}

def norm(s):
    s = unicodedata.normalize('NFD', s)
    return ''.join(c for c in s if unicodedata.category(c) != 'Mn').upper().strip()

# --- textos compartidos (para leer la columna T)
ss = files['xl/sharedStrings.xml'].decode('utf-8')
sis = re.findall(r'<si>(.*?)</si>', ss, re.S)
def si_text(x):
    return ''.join(re.findall(r'<t[^>]*>(.*?)</t>', x, re.S)).replace('&amp;', '&').replace('&lt;', '<').replace('&gt;', '>')
strings = [si_text(x) for x in sis]

def modulo(m):
    n = norm(m)
    if n.startswith('CHARLA') or n.startswith('CAPACITACION'):
        return 'Registro de Actividad'
    if n.startswith('INSPECCION PERIODICA VEHICULOS'):
        return 'Checklist Vehículos'
    return 'Evidencia'

def frecuencia(m):
    n = norm(m)
    if n.startswith('APLICAR PROTOCOLO') or n.startswith('APLICAR CUALITATIVA'):
        return 'Anual'
    if n.startswith('DEMARCAR') or n.startswith('INSTALACION'):
        return 'Una vez'
    if 'PERMANENTE' in n:
        return 'Diaria'
    if n.startswith('PERSONAL APTO'):
        return 'Anual'
    return 'Mensual'

# --- estilos: encabezado nuevo (como U17 con relleno amarillo) y nota
st = files['xl/styles.xml'].decode('utf-8')
nfills = int(re.search(r'<fills count="(\d+)"', st).group(1))
st = st.replace('<fills count="%d">' % nfills, '<fills count="%d">' % (nfills + 1), 1)
# Relleno amarillo (nota) y azul oscuro (encabezado nuevo, letra blanca).
st = st.replace('<fills count="%d">' % (nfills + 1), '<fills count="%d">' % (nfills + 2), 1)
st = st.replace('</fills>', '<fill><patternFill patternType="solid"><fgColor rgb="FFFFF2CC"/><bgColor indexed="64"/></patternFill></fill>'
                '<fill><patternFill patternType="solid"><fgColor rgb="FF1F4E79"/><bgColor indexed="64"/></patternFill></fill></fills>', 1)
nxf = int(re.search(r'<cellXfs count="(\d+)"', st).group(1))
xf_head = nxf
xf_nota = nxf + 1
new_xfs = (
    '<xf numFmtId="0" fontId="35" fillId="%d" borderId="53" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf>' % (nfills + 1)
    + '<xf numFmtId="0" fontId="40" fillId="%d" borderId="4" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="left" vertical="top" wrapText="1"/></xf>' % nfills
)
st = st.replace('<cellXfs count="%d">' % nxf, '<cellXfs count="%d">' % (nxf + 2), 1)
i = st.index('</cellXfs>')
st = st[:i] + new_xfs + st[i:]
files['xl/styles.xml'] = st.encode('utf-8')

# --- hoja IPER
x = files['xl/worksheets/sheet1.xml'].decode('utf-8')

def cell(ref, style, text):
    return ('<c r="%s" s="%d" t="inlineStr"><is><t xml:space="preserve">%s</t></is></c>'
            % (ref, style, escape(text)))

def add_cells(rn, cells_xml):
    global x
    m = re.search(r'(<row r="%d"[^>]*>)(.*?)(</row>)' % rn, x, re.S)
    head = re.sub(r'spans="(\d+):\d+"', r'spans="\1:23"', m.group(1))
    x = x[:m.start()] + head + m.group(2) + cells_xml + m.group(3) + x[m.end():]

NOTA = ("COLUMNAS NUEVAS PARA LA APP (V y W)\n"
        "REGISTRO EN APP: dónde se registra cada medida.\n"
        "FRECUENCIA: cada cuánto se hace; por defecto Mensual.\n"
        "Varias medidas en una celda: una línea por medida, en el mismo orden "
        "(una sola línea vale para todas).\n"
        "Diaria = 1 registro al mes en el programa.")
add_cells(9, cell('V9', xf_nota, NOTA))
add_cells(17, cell('V17', xf_head, 'REGISTRO EN APP') + cell('W17', xf_head, 'FRECUENCIA'))

resumen = []
for rn in range(18, 67):
    m = re.search(r'<row r="%d"[^>]*>.*?</row>' % rn, x, re.S)
    t = re.search(r'<c r="T%d" s="(\d+)" t="s"><v>(\d+)</v></c>' % rn, m.group(0))
    if not t:
        continue
    medidas = [l.strip() for l in strings[int(t.group(2))].split('\n') if l.strip()]
    mods = '\n'.join(modulo(l) for l in medidas)
    frs = '\n'.join(frecuencia(l) for l in medidas)
    add_cells(rn, cell('V%d' % rn, 97, mods) + cell('W%d' % rn, 97, frs))
    resumen.append((rn, medidas, mods.split('\n'), frs.split('\n')))

x = x.replace('<dimension ref="B1:U67"/>', '<dimension ref="B1:W67"/>', 1)
x = x.replace('<autoFilter ref="C17:U66"', '<autoFilter ref="C17:W66"', 1)
x = x.replace('<mergeCell ref="G2:U8"/>', '<mergeCell ref="G2:W8"/>', 1)
n = int(re.search(r'<mergeCells count="(\d+)">', x).group(1))
x = x.replace('<mergeCells count="%d">' % n, '<mergeCells count="%d"><mergeCell ref="V9:W15"/>' % (n + 1), 1)
x = x.replace('<col min="22" max="16384" width="11.42578125" style="75"/>',
              '<col min="22" max="22" width="42" style="75" customWidth="1"/>'
              '<col min="23" max="23" width="26" style="75" customWidth="1"/>'
              '<col min="24" max="16384" width="11.42578125" style="75"/>', 1)
modulos = 'Registro de Actividad,Checklist Vehículos,Registro de Visita,Inspección Extintores,AST,Evidencia'
frecs = 'Diaria,Semanal,Quincenal,Mensual,Bimestral,Trimestral,Cuatrimestral,Semestral,Anual,Una vez'
# Lista de ayuda sin bloquear: una celda con varias medidas lleva varias líneas.
dv = ('<dataValidations count="2">'
      '<dataValidation type="list" allowBlank="1" showInputMessage="1" showErrorMessage="0" sqref="V18:V66"><formula1>"%s"</formula1></dataValidation>'
      '<dataValidation type="list" allowBlank="1" showInputMessage="1" showErrorMessage="0" sqref="W18:W66"><formula1>"%s"</formula1></dataValidation>'
      '</dataValidations>') % (escape(modulos), escape(frecs))
i = x.index('<pageMargins')
x = x[:i] + dv + x[i:]
files['xl/worksheets/sheet1.xml'] = x.encode('utf-8')

# --- sin macros: libro normal .xlsx
ct = files['[Content_Types].xml'].decode('utf-8')
ct = ct.replace('application/vnd.ms-excel.sheet.macroEnabled.main+xml',
                'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml')
files['[Content_Types].xml'] = ct.encode('utf-8')

with zipfile.ZipFile(dst, 'w', zipfile.ZIP_DEFLATED) as z:
    for name in zin.namelist():
        z.writestr(name, files[name])
print('ok', dst)
for rn, med, mo, fr in resumen:  # lo que no es Mensual / Registro / Evidencia
    for a, b, c in zip(med, mo, fr):
        if c != 'Mensual' or b != 'Evidencia' and not b.startswith('Registro'):
            print(rn, '|', a[:60], '|', b, '|', c)
