import "server-only";
import { redirect } from "next/navigation";
import { sesionSupabase } from "./supabase/server";
import { admin } from "./supabase/admin";

export type Tienda = { clave: string; nombre: string };
export type Acceso = {
  email: string;
  nombre: string;
  rol: "dueno" | "gerente" | "regional" | "comercial";
  permisos: string[];
  inicioMin: number; resetMin: number;
  tiendas: Tienda[]; // tiendas que puede ver (el dueno ve todas)
};

// Quien es el usuario y que tiendas puede ver. Sin registro en "usuarios" = sin acceso.
export async function obtenerAcceso(): Promise<Acceso | null> {
  const s = await sesionSupabase();
  const { data } = await s.auth.getUser();
  const email = data.user?.email?.toLowerCase();
  if (!email) redirect("/login");
  return cargarAcceso(email);
}

// Igual, pero sin redirigir: para acciones del servidor que responden a la pagina ya abierta. null = sin sesion o sin acceso.
export async function obtenerAccesoSilencioso(): Promise<Acceso | null> {
  const s = await sesionSupabase();
  const { data } = await s.auth.getUser();
  const email = data.user?.email?.toLowerCase();
  if (!email) return null;
  return cargarAcceso(email);
}

async function cargarAcceso(email: string): Promise<Acceso | null> {
  const db = admin();
  const { data: u } = await db.from("usuarios").select("email,nombre,rol,activo,inicio_min,reset_min").ilike("email", email).maybeSingle();
  if (!u || !u.activo) return null;

  let tiendas: Tienda[] = [];
  if (u.rol === "dueno" || u.rol === "regional") {
    const { data: t } = await db.from("tiendas").select("clave,nombre").eq("activa", true).order("clave");
    tiendas = (t ?? []) as Tienda[];
  } else {
    const { data: ut } = await db.from("usuario_tiendas").select("clave_muebleria").ilike("email", email);
    const claves = (ut ?? []).map((r) => r.clave_muebleria as string);
    if (claves.length) {
      const { data: t } = await db.from("tiendas").select("clave,nombre").in("clave", claves).order("clave");
      tiendas = (t ?? []) as Tienda[];
    }
  }
  const { data: permisos, error } = await db.from("permisos_pestanas").select("pestana").eq("rol", u.rol).eq("permitido", true);
  if (error) throw new Error("Ejecuta la migración de roles en Supabase.");
  return { inicioMin:u.inicio_min, resetMin:u.reset_min, email, nombre: u.nombre ?? email, rol: u.rol, tiendas, permisos: (permisos ?? []).map(p => p.pestana as string) };
}

export const ADMIN_EMAIL = "rescobedo@crediland.com.mx";
export const PESTANAS = [{ id: "inicio", href: "/", etiqueta: "Inicio" }, { id: "dia", href: "/dia", etiqueta: "Día" }, { id: "mes", href: "/mes", etiqueta: "Mes" }, { id: "anio", href: "/anio", etiqueta: "Año" }, { id: "indicadores", href: "/indicadores", etiqueta: "Indicadores" }, {id:"pareto",href:"/pareto",etiqueta:"Ventas 80-20"},{id:"inventarios",href:"/inventarios",etiqueta:"Inventarios"},{id:"proveedores",href:"/proveedores",etiqueta:"Proveedores"}];
export const esAdmin = (a: Acceso | null) => !!a && a.email === ADMIN_EMAIL && a.rol === "dueno";
export const puedeVer = (a: Acceso, id: string) => a.rol === "dueno" || (["pareto","inventarios","proveedores"].includes(id) ? a.rol === "comercial" && a.permisos.includes(id) : a.rol === "comercial" ? id === "inicio" : a.permisos.includes(id));
export function exigirPestana(a: Acceso, id: string) { if (!puedeVer(a,id)) redirect("/sin-acceso"); }
export function menu(a: Acceso, actual: string, q = "") {
 void q;
 const items = PESTANAS.filter(p => puedeVer(a,p.id)).map(p => ({href: p.href, etiqueta:p.etiqueta, activo:p.id===actual}));
 if (esAdmin(a)) items.push({href:"/contrasenas",etiqueta:"Contraseñas",activo:actual==="contrasenas"},{href:"/administracion",etiqueta:"Administración",activo:actual==="administracion"});
 return items;
}
