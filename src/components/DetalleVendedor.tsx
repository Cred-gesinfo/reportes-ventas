import { pesos, num, dif } from "@/lib/format";
import type { DetalleVendedor } from "@/lib/reporte";

const DIAS = ["dom", "lun", "mar", "mié", "jue", "vie", "sáb"];
const MESES = ["ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic"];
const etq = (anio: number, mes: number, d: number) => `${DIAS[new Date(Date.UTC(anio, mes - 1, d)).getUTCDay()]} ${d}/${MESES[mes - 1]}`;
const diasDe = (anio: number, mes: number) => new Date(Date.UTC(anio, mes, 0)).getUTCDate();
const pct = (a: number, b: number) => (b ? `${a >= b ? "+" : ""}${(((a - b) / Math.abs(b)) * 100).toFixed(1)}%` : "—");

// Venta de un vendedor dia por dia: este año contra el MISMO DIA (misma fecha) del año pasado, con la cuota del mes.
export function DetalleVendedorDias({ datos, fecha, cerrado }: { datos: DetalleVendedor; fecha: string; cerrado?: boolean }) {
  const [y, m, dHoy] = fecha.split("-").map(Number);
  const nDias = Math.max(diasDe(y, m), diasDe(y - 1, m));
  const porDia = new Map(datos.dias.map((x) => [x.d, x]));
  const max = Math.max(1, ...datos.dias.map((x) => Math.max(x.a, x.l)));
  const t = datos.total;
  const alcance = t.cuota > 0 ? (t.a / t.cuota) * 100 : null;
  const faltan = t.cuota - t.a;

  return (
    <div className="detalle-vend">
      <div className="scroll">
        <table>
          <thead>
            <tr>
              <th>Día {y}</th>
              <th>Venta</th>
              <th className="n">Piezas</th>
              <th className="n">Tickets</th>
              <th>Día {y - 1}</th>
              <th className="n">Venta año pasado</th>
              <th className="n">Dif. $</th>
              <th className="n">Var. %</th>
            </tr>
          </thead>
          <tbody>
            {Array.from({ length: nDias }, (_, i) => i + 1).map((d) => {
              const x = porDia.get(d);
              const futuro = !cerrado && d > dHoy;
              const a = x?.a ?? 0;
              const l = x?.l ?? 0;
              const sinVenta = !futuro && a === 0;
              const dv = a - l;
              return (
                <tr key={d} className={(futuro ? "futuro " : "") + (d === dHoy ? "hoy-fila" : "")}>
                  <td>{d <= diasDe(y, m) ? etq(y, m, d) : "—"}</td>
                  <td>
                    {futuro ? (
                      <span className="muted">—</span>
                    ) : sinVenta ? (
                      <span className="muted">sin venta</span>
                    ) : (
                      <div className="barra">
                        <span style={{ width: `${Math.max(0, (a / max) * 100)}%` }} />
                        <b>{pesos(a)}</b>
                      </div>
                    )}
                  </td>
                  <td className="n">{futuro || !x?.ua ? "" : num(x.ua)}</td>
                  <td className="n">{futuro || !x?.ta ? "" : num(x.ta)}</td>
                  <td className="muted">{d <= diasDe(y - 1, m) ? etq(y - 1, m, d) : "—"}</td>
                  <td className="n muted">{l ? pesos(l) : ""}</td>
                  <td className={"n " + (futuro || (!a && !l) ? "" : dv >= 0 ? "pos" : "neg")}>{futuro || (!a && !l) ? "" : dif(dv)}</td>
                  <td className={"n " + (futuro || !l ? "" : dv >= 0 ? "pos" : "neg")}>{futuro || !l ? "" : pct(a, l)}</td>
                </tr>
              );
            })}
          </tbody>
          <tfoot>
            <tr>
              <td>{cerrado ? "Mes cerrado" : "A la fecha"}</td>
              <td>{pesos(t.a)}</td>
              <td className="n">{num(t.ua)}</td>
              <td className="n">{num(t.ta)}</td>
              <td>{cerrado ? "Mes completo" : "a la misma fecha"}</td>
              <td className="n">{pesos(t.lc)}</td>
              <td className={"n " + (t.a >= t.lc ? "pos" : "neg")}>{dif(t.a - t.lc)}</td>
              <td className={"n " + (t.a >= t.lc ? "pos" : "neg")}>{pct(t.a, t.lc)}</td>
            </tr>
            <tr className="cuota-fila">
              <td>Cuota del mes</td>
              <td colSpan={3}>Mes completo del año pasado: <b>{pesos(t.cuota)}</b></td>
              <td colSpan={2}>Alcance: <b className={alcance !== null && alcance >= 100 ? "pos" : ""}>{alcance === null ? "—" : `${alcance.toFixed(1)}%`}</b></td>
              <td colSpan={2} className="n">{alcance === null ? "" : faltan > 0 ? `Faltan ${pesos(faltan)}` : `Superada por ${pesos(-faltan)}`}</td>
            </tr>
          </tfoot>
        </table>
      </div>
    </div>
  );
}
