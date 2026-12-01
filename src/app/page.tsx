import {obtenerAcceso,exigirPestana} from "@/lib/acceso";
import {consultar,ahoraMx,sumaDias,ultimaActualizacion,type Reporte} from "@/lib/reporte";
import {Cabecera} from "@/components/Cabecera";
import {AutoRefresco} from "@/components/AutoRefresco";
import {pesos,varPct,fechaLarga} from "@/lib/format";
import {redirect} from "next/navigation";
export const dynamic="force-dynamic";
function Resumen({r,otro}:{r:Reporte;otro?:Reporte}){
 const nombres=Array.from(new Set([...r.formas,...(otro?.formas??[])].map(f=>f.nombre)));
 const filas=[...nombres.map(nombre=>{const f=r.formas.find(x=>x.nombre===nombre);return {nombre,a:f?.a??0,l:f?.l??0,c:f?.c??0,otro:otro?.formas.find(x=>x.nombre===nombre)?.l??0}}),{nombre:"TOTAL",a:r.total.a,l:r.total.l,c:r.cuota,otro:otro?.total.l??0}];
 return <div className="resumen-scroll"><table><thead><tr><th>Tipo de venta</th><th>Actual</th><th>{otro?"Mismo día":"Año anterior"}</th><th>Var. %</th>{otro&&<><th>Misma fecha</th><th>Var. %</th></>}<th>Cuota</th><th>Alcance</th><th>Faltante / excedente</th></tr></thead><tbody>{filas.map(f=><tr key={f.nombre}><th>{f.nombre}</th><td>{pesos(f.a)}</td><td>{pesos(f.l)}</td><td>{varPct(f.a,f.l)??"—"}</td>{otro&&<><td>{pesos(f.otro)}</td><td>{varPct(f.a,f.otro)??"—"}</td></>}<td>{pesos(f.c)}</td><td>{f.c>0?`${(100*f.a/f.c).toFixed(1)}%`:"—"}</td><td>{f.c>0?pesos(f.a-f.c):"—"}</td></tr>)}</tbody></table></div>
}
export default async function Page({searchParams}:{searchParams:Promise<Record<string,string|string[]|undefined>>}){
 const a=await obtenerAcceso();if(!a||!a.tiendas.length)redirect("/sin-acceso");exigirPestana(a,"inicio");
 const sp=await searchParams;const sel=a.tiendas.find(t=>t.clave===sp.tienda);const tiendas=sel?[sel.clave]:a.rol==="gerente"?a.tiendas.map(t=>t.clave):null;
 const fecha=sumaDias(ahoraMx().hoy,-1);const [dia,otra,mes,anio,actualizado]=await Promise.all([consultar({fecha,tiendas,periodo:"dia",modo:"semana"}),consultar({fecha,tiendas,periodo:"dia",modo:"fecha"}),consultar({fecha,tiendas,periodo:"mes",modo:"fecha"}),consultar({fecha,tiendas,periodo:"anio",modo:"fecha"}),ultimaActualizacion()]);
 return <div className="app"><Cabecera a={a} actual="inicio" q={sel?new URLSearchParams({tienda:sel.clave}).toString():""}/><main className="pagina inicio"><h1>{sel?.nombre??(a.tiendas.length===1?a.tiendas[0].nombre:a.rol==="gerente"?"Mis tiendas":"Todas las tiendas")}</h1><p>Resumen ejecutivo al cierre de {fechaLarga(fecha)} · <AutoRefresco inicial={actualizado}/></p>{a.tiendas.length>1&&<form className="filtros"><label>Tienda<select name="tienda" defaultValue={sel?.clave??""}><option value="">Todas las autorizadas</option>{a.tiendas.map(t=><option key={t.clave} value={t.clave}>{t.nombre}</option>)}</select></label><button>Consultar</button></form>}<section className="resumen-panel"><h2>Venta del día anterior</h2><p>Mismo día: {fechaLarga(dia.lHasta)} · Misma fecha: {fechaLarga(otra.lHasta)}</p><Resumen r={dia.r} otro={otra.r}/></section><section className="resumen-panel"><h2>Acumulado del mes</h2><Resumen r={mes.r}/></section><section className="resumen-panel"><h2>Acumulado del año</h2><Resumen r={anio.r}/></section></main></div>
}
