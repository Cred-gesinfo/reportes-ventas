"use client";
import { Fragment, useCallback, useEffect, useRef, useState } from "react";
import { detalleVendedorMes } from "@/app/acciones-datos";
import type { DetalleVendedor, Fila } from "@/lib/reporte";
import { pesos, dif, varPct, clase } from "@/lib/format";
import { DetalleVendedorDias } from "./DetalleVendedor";

type Estado = { cargando: boolean; datos?: DetalleVendedor; error?: string };

// Tabla de vendedores del mes. Al tocar un vendedor se abre su venta dia por dia (respeta tienda y forma de pago elegidas).
export function TablaVendedoresMes({ filas, ay, ly, fecha, tienda, forma, cargaId, cerrado }: {
  filas: Fila[]; ay: string; ly: string; fecha: string; tienda: string; forma: string; cargaId: string | null; cerrado?: boolean;
}) {
  const [abierto, setAbierto] = useState<string | null>(null);
  const [estado, setEstado] = useState<Record<string, Estado>>({});
  const vivo = useRef(true);
  useEffect(() => { vivo.current = true; return () => { vivo.current = false; }; }, []);

  const cargar = useCallback(async (clave: string) => {
    setEstado((e) => ({ ...e, [clave]: { ...e[clave], cargando: true, error: undefined } }));
    const r = await detalleVendedorMes({ fecha, vend: clave, tienda, forma, cerrado });
    if (!vivo.current) return;
    setEstado((e) => ({ ...e, [clave]: r.ok ? { cargando: false, datos: r.datos } : { cargando: false, datos: e[clave]?.datos, error: r.error } }));
  }, [fecha, tienda, forma, cerrado]);

  // Llegaron datos nuevos (carga automatica): refresca el vendedor que esta abierto
  const primera = useRef(true);
  useEffect(() => {
    if (primera.current) { primera.current = false; return; }
    if (abierto !== null) void cargar(abierto);
  }, [cargaId]); // eslint-disable-line react-hooks/exhaustive-deps

  function alternar(clave: string) {
    if (abierto === clave) { setAbierto(null); return; }
    setAbierto(clave);
    if (!estado[clave]?.datos) void cargar(clave);
  }

  if (!filas.length) return <p className="muted">Sin datos para mostrar.</p>;
  return (
    <div className="scroll">
      <table>
        <thead>
          <tr>
            <th>Vendedor <span className="ayuda-fila">(toca uno para ver su venta día por día)</span></th>
            <th className="n">{ay}</th>
            <th className="n">{ly}</th>
            <th className="n">Dif. $</th>
            <th className="n">Var. %</th>
          </tr>
        </thead>
        <tbody>
          {filas.map((f) => {
            const k = f.clave ?? "";
            const abierta = abierto === k;
            const e = estado[k];
            return (
              <Fragment key={k + f.nombre}>
                <tr
                  className={"clic " + (abierta ? "activa-fila" : "")}
                  onClick={() => alternar(k)}
                  onKeyDown={(ev) => { if (ev.key === "Enter" || ev.key === " ") { ev.preventDefault(); alternar(k); } }}
                  tabIndex={0}
                  role="button"
                  aria-expanded={abierta}
                >
                  <td><span className="chev">{abierta ? "▾" : "▸"}</span> {f.nombre}</td>
                  <td className="n">{pesos(f.a)}</td>
                  <td className="n muted">{pesos(f.l)}</td>
                  <td className={"n " + clase(f.a - f.l)}>{dif(f.a - f.l)}</td>
                  <td className={"n " + clase(f.a - f.l)}>{varPct(f.a, f.l) ?? "—"}</td>
                </tr>
                {abierta && (
                  <tr className="fila-detalle">
                    <td colSpan={5}>
                      <div className="detalle-cab">
                        <b>{f.nombre}</b> · venta día por día de {fecha.slice(0, 7)} contra el mismo día del año pasado
                      </div>
                      {e?.datos ? (
                        <>
                          {e.cargando && <p className="muted chico">Actualizando…</p>}
                          <DetalleVendedorDias datos={e.datos} fecha={fecha} cerrado={cerrado} />
                        </>
                      ) : e?.error ? (
                        <p className="error">No se pudo cargar el detalle: {e.error} <button type="button" className="link" onClick={() => void cargar(k)}>Reintentar</button></p>
                      ) : (
                        <p className="muted"><span className="mini-engrane" aria-hidden="true" /> Cargando el detalle…</p>
                      )}
                    </td>
                  </tr>
                )}
              </Fragment>
            );
          })}
        </tbody>
      </table>
    </div>
  );
}
