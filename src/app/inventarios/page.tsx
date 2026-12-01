import {obtenerAcceso,exigirPestana} from '@/lib/acceso';
import {admin} from '@/lib/supabase/admin';
import {Cabecera} from '@/components/Cabecera';
import {Pareto} from '@/components/Pareto';
import {ahoraMx} from '@/lib/reporte';
import {redirect} from 'next/navigation';
export const dynamic='force-dynamic';
export default async function Page({searchParams}:{searchParams:Promise<Record<string,string|undefined>>}){
 const a=await obtenerAcceso();if(!a)redirect('/sin-acceso');exigirPestana(a,'inventarios');
 const sp=await searchParams;const hoy=ahoraMx().hoy;const fecha=typeof sp.fecha==='string'&&/^\d{4}-\d{2}-\d{2}$/.test(sp.fecha)&&sp.fecha<=hoy?sp.fecha:hoy;
 const {data,error}=await admin().from('pareto_cortes').select('datos,actualizado').eq('fecha',fecha).maybeSingle();
 return <><Cabecera a={a} actual="inventarios"/><main className="pagina comercial-ancho"><Pareto inventario fecha={fecha} hoy={hoy} datos={data?.datos??[]} actualizado={data?.actualizado??null} error={!!error}/></main></>;
}
