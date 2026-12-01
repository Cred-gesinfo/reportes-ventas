import { pesos, dif, fechaLarga, clase } from "@/lib/format";

type H = { hr: number; a: number; l: number };
const variacion = (a: number, l: number) => l === 0 ? "—" : `${a > l ? "+" : ""}${((a-l)/Math.abs(l)*100).toFixed(1)}%`;

export function Horas({ horas, corte, ay, fechaMeta }: { horas: H[]; corte: number | null; ay: string; fechaMeta?: string | null }) {
  const filas = horas.filter(h => h.a !== 0 || h.l !== 0).sort((a,b) => a.hr-b.hr);
  if (!filas.length) return <p className="muted">Sin datos para mostrar.</p>;
  let a = 0, l = 0, comparable = 0;
  const datos = filas.map(h => {
    const ok = corte === null || h.hr < corte;
    l += h.l;
    if (ok) { a += h.a; comparable += h.l; }
    return { hr: h.hr, ok, hora: h.a, a, l };
  });
  return <div className="scroll">
    <table>
      <thead><tr><th>Acumulado hasta las</th><th className="n">Venta hora {ay}</th><th className="n">{ay} acum.</th><th className="n">Año anterior acum.</th><th className="n">Variación acum. %</th><th className="n">Diferencia acum. $</th></tr></thead>
      <tbody>{datos.map(d => <tr key={d.hr} className={d.ok ? "" : "pendiente"}>
        <td>{String(d.hr+1).padStart(2,"0")}:00</td><td className="n">{d.ok ? pesos(d.hora) : "—"}</td><td className="n">{d.ok ? pesos(d.a) : "—"}</td><td className="n">{pesos(d.l)}</td>
        <td className={"n " + (d.ok && d.l !== 0 ? clase(d.a-d.l) : "")}>{d.ok ? variacion(d.a,d.l) : "—"}</td>
        <td className={"n " + (d.ok ? clase(d.a-d.l) : "")}>{d.ok ? dif(d.a-d.l) : "—"}</td>
      </tr>)}</tbody>
      <tfoot><tr><td>{corte === null ? "DÍA" : `TOTAL hasta ${String(corte).padStart(2,"0")}:00`}</td><td className="n">{pesos(a)}</td><td className="n">{pesos(a)}</td><td className="n">{pesos(comparable)}</td><td className={"n " + (comparable !== 0 ? clase(a-comparable) : "")}>{variacion(a,comparable)}</td><td className={"n " + clase(a-comparable)}>{dif(a-comparable)}</td></tr></tfoot>
    </table>
    <p className="muted chico nota">Comparativo: {fechaMeta ? fechaLarga(fechaMeta) : "año anterior"}. La variación compara los acumulados hasta la misma hora. Las horas pendientes solo muestran el histórico; sin base histórica, el porcentaje no aplica.</p>
  </div>;
}
