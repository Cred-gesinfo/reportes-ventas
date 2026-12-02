"use server";
import { obtenerAccesoSilencioso, puedeVer } from "@/lib/acceso";
import { consultarVendedorDias, ultimaActualizacion, type DetalleVendedor } from "@/lib/reporte";
import { FORMAS } from "@/lib/formas";

export type EntradaDetalle = { fecha: string; cerrado?: boolean; vend: string; tienda: string; forma: string };
export type SalidaDetalle = { ok: true; datos: DetalleVendedor } | { ok: false; error: string };

// Detalle dia por dia de un vendedor. Respeta las tiendas que el usuario puede ver y los filtros de la pagina.
export async function detalleVendedorMes(e: EntradaDetalle): Promise<SalidaDetalle> {
  try {
    const acceso = await obtenerAccesoSilencioso();
    if (!acceso || !acceso.tiendas.length || !puedeVer(acceso, "mes")) return { ok: false, error: "Sin acceso. Vuelve a iniciar sesión." };
    if (!/^\d{4}-\d{2}-\d{2}$/.test(e.fecha)) return { ok: false, error: "Fecha no válida." };
    if (typeof e.vend !== "string" || e.vend.length > 40) return { ok: false, error: "Vendedor no válido." };

    const claves = acceso.tiendas.map((t) => t.clave);
    const sel = e.tienda && claves.includes(e.tienda) ? [e.tienda] : null;
    const tiendas = sel ?? (acceso.rol !== "gerente" ? null : claves); // un gerente nunca ve fuera de sus tiendas
    const forma = FORMAS.find((f) => f.v === e.forma)?.v ?? null;

    const datos = await consultarVendedorDias({
      fecha: e.fecha,
      cerrado: e.cerrado === true,
      vend: e.vend,
      tiendas,
      formas: forma ? [forma] : null,
      ultimaCarga: await ultimaActualizacion(),
    });
    return { ok: true, datos };
  } catch (err) {
    return { ok: false, error: err instanceof Error ? err.message : "No se pudo cargar el detalle." };
  }
}
