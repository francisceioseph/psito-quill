#!/usr/bin/env python3
"""Prepara o perfil de uma sonda do M7: copia o perfil do Quill (só lê o
original) para <pasta>/perfil-lo e, conforme as opções, escreve as cores da
Revisão no registrymodifications.xcu ou acrescenta a macro de sonda
CoresRevisao à cópia da biblioteca PsitoQuill.

Uso: m7-perfil.py <pasta> [--cores] [--atributo] [--macro]
"""
import os, re, shutil, sys

dest = os.path.join(sys.argv[1], 'perfil-lo')
opts = set(sys.argv[2:])
orig = os.path.expanduser('~/.config/psito-quill/lo-profile')
shutil.rmtree(dest, ignore_errors=True)
shutil.copytree(orig, dest, ignore=shutil.ignore_patterns('.lock', 'backup'))

reg = os.path.join(dest, 'user', 'registrymodifications.xcu')
text = open(reg, encoding='utf-8').read()
text = re.sub(r'<item oor:path="/org.openoffice.Office.Writer/Revision[^\n]*\n', '', text)

def prop(path, name, value):
    return (f'<item oor:path="{path}"><prop oor:name="{name}" oor:op="fuse">'
            f'<value>{value}</value></prop></item>\n')

td = '/org.openoffice.Office.Writer/Revision/TextDisplay'
items = ''
if '--cores' in opts:
    items += prop(f'{td}/Insert', 'Color', 0x1F5FBF)
    items += prop(f'{td}/Delete', 'Color', 0xC0262D)
if '--atributo' in opts:
    items += prop(f'{td}/ChangedAttribute', 'Color', 0x2E7D32)
    items += prop('/org.openoffice.Office.Writer/Revision/LinesChanged', 'Color', 0x7B1FA2)
text = text.replace('</oor:items>', items + '</oor:items>')
open(reg, 'w', encoding='utf-8').write(text)

if '--macro' in opts:
    xba = os.path.join(dest, 'user', 'basic', 'PsitoQuill', 'Referencias.xba')
    code = '''
Sub CoresRevisao(ins As String, del As String)
  Dim p(0) As New com.sun.star.beans.PropertyValue
  p(0).Name = &quot;nodepath&quot;
  p(0).Value = &quot;/org.openoffice.Office.Writer/Revision/TextDisplay&quot;
  Dim cp As Object, ua As Object
  cp = createUnoService(&quot;com.sun.star.configuration.ConfigurationProvider&quot;)
  ua = cp.createInstanceWithArguments(&quot;com.sun.star.configuration.ConfigurationUpdateAccess&quot;, p())
  ua.getByName(&quot;Insert&quot;).setPropertyValue(&quot;Color&quot;, CLng(ins))
  ua.getByName(&quot;Delete&quot;).setPropertyValue(&quot;Color&quot;, CLng(del))
  ua.commitChanges()
End Sub
'''
    t = open(xba, encoding='utf-8').read()
    t = t.replace('</script:module>', code + '</script:module>')
    open(xba, 'w', encoding='utf-8').write(t)
print('perfil em', dest, sorted(opts))
