"""
Ejecutar análisis inmobiliario - USA Real Estate Dataset
Corre todas las queries en orden y muestra resultados.

USO:
    python ejecutar.py

(Ejecutar desde la carpeta portafolio/analisis-inmobiliario/)
"""
import duckdb

con = duckdb.connect()

archivos = [
    "queries/01_exploracion.sql",
    "queries/02_limpieza.sql",
    "queries/03_tendencias_precio.sql",
    "queries/04_analisis_geografico.sql",
    "queries/05_segmentacion_avanzada.sql",
]

for archivo in archivos:
    print("\n" + "=" * 60)
    print(f"  EJECUTANDO: {archivo}")
    print("=" * 60)

    sql = open(archivo, encoding="utf-8").read()

    for i, query in enumerate(sql.split(";")):
        q = query.strip()
        # Saltar comentarios sueltos y líneas vacías
        lineas = [l for l in q.split("\n") if l.strip() and not l.strip().startswith("--")]
        if not lineas:
            continue
        try:
            result = con.sql(q)
            if result:
                result.show()
                print()
        except Exception as e:
            print(f"  [!] Error: {e}\n")

print("\n" + "=" * 60)
print("  ANÁLISIS COMPLETO")
print("=" * 60)
