"use client";
import { useMemo, useState } from "react";
import { fechaLarga } from "@/lib/format";

type H = { hr: number; a: number; l: number };

const W = 760, H_ = 300, ML = 64, MR = 26, MT = 16, MB = 34;
const pw = W - ML - MR, ph = H_ - MT - MB;
const pesos = (n: number) => "$" + new Intl.NumberFormat("es-MX", { maximumFractionDigits: 0 }).format(Math.round(n));
const corto = (n: number) => (n >= 1e6 ? `$${(n / 1e6).toFixed(n >= 1e7 ? 0 : 1)}M` : n >= 1e3 ? `$${Math.round(n / 1e3)}K` : `$${Math.round(n)}`);
const hh = (h: number) => `${String(h).padStart(2, "0")}:00`;

function paso(max: number) {
  const bruto = max / 4;
  const mag = Math.pow(10, Math.floor(Math.log10(bruto || 1)));
  const f = bruto / mag;
  return (f <= 1 ? 1 : f <= 2 ? 2 : f <= 5 ? 5 : 10) * mag;
}

// Venta del dia ACUMULADA hora por hora contra la META acumulada (el mismo dia del año pasado, dia completo).
// Cada punto es "hasta las HH:00": lo vendido desde la apertura hasta esa hora, no la venta de esa hora sola.
export function GraficaHoras({ horas, corte, fechaMeta }: { horas: H[]; corte: number | null; fechaMeta?: string | null }) {
  const [hover, setHover] = useState<number | null>(null);

  const d = useMemo(() => {
    const con = horas.filter((x) => x.a !== 0 || x.l !== 0);
    if (!con.length) return null;
    const hMin = Math.min(...con.map((x) => x.hr));
    const hMax = Math.max(...con.map((x) => x.hr));
    const n = hMax - hMin + 1; // horas del dia con actividad
    const porHora = new Map(horas.map((x) => [x.hr, x]));
    const cerrada = (hr: number) => corte === null || hr < corte;
    const cumL: number[] = [0], cumA: number[] = [0];
    let ultima = 0; // ultimo punto con venta ya cerrada
    for (let i = 1; i <= n; i++) {
      const hr = hMin + i - 1;
      const x = porHora.get(hr);
      cumL[i] = cumL[i - 1] + (x?.l ?? 0);
      cumA[i] = cumA[i - 1] + (cerrada(hr) ? (x?.a ?? 0) : 0);
      if (cerrada(hr)) ultima = i;
    }
    return { hMin, n, cumL, cumA, ultima };
  }, [horas, corte]);

  if (!d) return null;
  const { hMin, n, cumL, cumA, ultima } = d;
  const maxV = Math.max(1, cumL[n], cumA[ultima]);
  const st = paso(maxV * 1.05);
  const yMax = Math.ceil((maxV * 1.05) / st) * st;
  const y = (v: number) => MT + ph - (v / yMax) * ph;
  const x = (i: number) => ML + (i / n) * pw;
  const ticks: number[] = [];
  for (let v = 0; v <= yMax + 1e-6; v += st) ticks.push(v);
  const ruta = (arr: number[], hasta: number) => Array.from({ length: hasta + 1 }, (_, i) => `${i ? "L" : "M"}${x(i).toFixed(1)},${y(arr[i]).toFixed(1)}`).join(" ");
  const cada = n > 14 ? 2 : 1;

  const h = hover ?? Math.max(1, ultima);
  const hora = hMin + h - 1; // hora a la que termina el punto h
  const cerrado = h <= ultima;
  const ventaAcum = cerrado ? cumA[h] : null;
  const meta = cumL[h];
  const alc = ventaAcum !== null && meta > 0 ? (ventaAcum / meta) * 100 : null;
  const falta = meta - cumA[ultima]; // lo que falta, con lo vendido hasta ahora, para llegar a la meta de esa hora
  const faltaH = cerrado && ventaAcum !== null ? meta - ventaAcum : falta;

  function mover(e: React.MouseEvent<SVGSVGElement>) {
    const r = e.currentTarget.getBoundingClientRect();
    const xv = ((e.clientX - r.left) * W) / r.width;
    setHover(Math.min(n, Math.max(1, Math.round(((xv - ML) / pw) * n))));
  }

  return (
    <div className="grafica-horas">
      <p className="muted chico">
        Venta acumulada del día contra la meta acumulada{fechaMeta ? ` (mismo día del año pasado: ${fechaLarga(fechaMeta)})` : ""}. Cada punto es “hasta las HH:00”.
      </p>
      <div className="scroll grafica">
        <svg viewBox={`0 0 ${W} ${H_}`} role="img" aria-label="Venta acumulada por hora, este año contra el año pasado" onMouseMove={mover} onMouseLeave={() => setHover(null)}>
          {ticks.map((v) => (
            <g key={v}>
              <line x1={ML} x2={W - MR} y1={y(v)} y2={y(v)} className="rej" />
              <text x={ML - 8} y={y(v) + 4} textAnchor="end" className="eje">{corto(v)}</text>
            </g>
          ))}
          {Array.from({ length: n }, (_, k) => k + 1).filter((i) => i % cada === 0 || i === n).map((i) => (
            <text key={i} x={x(i)} y={H_ - 12} textAnchor="middle" className="eje">{hh(hMin + i)}</text>
          ))}
          {/* La meta (año pasado) se dibuja COMPLETA hasta el cierre del dia, aunque aun no lleguen esas horas */}
          <path d={ruta(cumL, n)} className="l-l" />
          <path d={ruta(cumA, ultima)} className="l-a" />
          {ultima < n && <line x1={x(ultima)} x2={x(ultima)} y1={MT} y2={MT + ph} className="hoy" />}
          {Array.from({ length: n }, (_, k) => k + 1).map((i) => (
            <circle key={"l" + i} cx={x(i)} cy={y(cumL[i])} r={2.4} className="p-l" />
          ))}
          {Array.from({ length: ultima }, (_, k) => k + 1).map((i) => (
            <circle key={"a" + i} cx={x(i)} cy={y(cumA[i])} r={i === ultima ? 4.6 : 2.8} className="p-a" />
          ))}
          <text x={x(n)} y={y(cumL[n]) - 9} textAnchor="end" className="etq">Meta del día {corto(cumL[n])}</text>
          {hover !== null && <line x1={x(hover)} x2={x(hover)} y1={MT} y2={MT + ph} className="guia" />}
        </svg>
      </div>
      <p className="lectura">
        <b>Hasta las {hh(hora + 1)}</b> ·{" "}
        <span className="k-a">Este año: {ventaAcum === null ? "sin venta aún" : pesos(ventaAcum)}</span> ·{" "}
        <span className="k-l">Meta (año pasado): {pesos(meta)}</span>
        {alc !== null && <> · Alcance <b className={alc >= 100 ? "pos" : "neg"}>{alc.toFixed(1)}%</b></>}
        {faltaH > 0 ? (
          <> · {cerrado ? "Faltan" : "Para llegar a esa meta faltan"} <b>{pesos(faltaH)}</b> ({meta > 0 ? ((faltaH / meta) * 100).toFixed(1) : "0"}%)</>
        ) : (
          <> · <b className="pos">Meta superada por {pesos(-faltaH)}</b></>
        )}
      </p>
    </div>
  );
}
