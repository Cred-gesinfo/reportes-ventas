import {type Acceso,menu} from "@/lib/acceso";
import {NavTabs} from "./NavTabs";
import {cerrarSesion} from "@/app/acciones";
export function Cabecera({a,actual,q=""}:{a:Acceso;actual:string;q?:string}){return <header className="top"><img src="/logo.png" className="logo" alt="Crediland"/><NavTabs inicioMin={a.inicioMin} resetMin={a.resetMin} email={a.email} items={menu(a,actual,q)}/><div className="quien"><span>{a.nombre}</span><form action={cerrarSesion}><button className="link">Salir</button></form></div></header>}
