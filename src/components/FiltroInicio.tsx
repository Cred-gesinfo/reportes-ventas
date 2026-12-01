"use client";
import {useRouter} from "next/navigation";
import {useTransition,useEffect} from "react";
import {avisarCarga} from "@/lib/carga";
export function FiltroInicio({tiendas,seleccion}:{tiendas:{clave:string;nombre:string}[];seleccion:string}){const router=useRouter();const [pending,start]=useTransition();useEffect(()=>{avisarCarga("filtro-inicio",pending,"/");return()=>avisarCarga("filtro-inicio",false,"/")},[pending]);return <form className="dash-filter" onSubmit={e=>{e.preventDefault();const v=String(new FormData(e.currentTarget).get("tienda")||"");start(()=>router.replace(v?"/?tienda="+encodeURIComponent(v):"/"));}}><label htmlFor="dash-tienda">Tienda</label><select key={seleccion} id="dash-tienda" name="tienda" defaultValue={seleccion}><option value="">Todas las autorizadas</option>{tiendas.map(t=><option key={t.clave} value={t.clave}>{t.nombre}</option>)}</select><button>Consultar</button></form>}
