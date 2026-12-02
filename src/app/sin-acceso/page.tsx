import {cerrarSesion} from "@/app/acciones";
import {obtenerAcceso,menu} from "@/lib/acceso";
import {NavTabs} from "@/components/NavTabs";
export const dynamic="force-dynamic";
export default async function Page(){const a=await obtenerAcceso();return <main className="pagina"><h1>Sin acceso</h1><p>Solicita autorización al administrador.</p>{a && <NavTabs inicioMin={a.inicioMin} resetMin={a.resetMin} email={a.email} items={menu(a,"")} />}<form action={cerrarSesion}><button>Salir</button></form></main>}
