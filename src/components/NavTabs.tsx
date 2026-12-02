"use client";
import { useEffect, useState, useTransition } from "react";
import { useRouter } from "next/navigation";
import { destinoGuardado, guardarSeleccion } from "./Inactividad";
import { avisarCarga } from "@/lib/carga";

type Item = { href: string; etiqueta: string; activo: boolean };

// Pestanas Dia / Acumulado / Anio. Mantienen la pagina actual a la vista y muestran la pantalla de carga mientras llega la nueva.
export function NavTabs({ items,inicioMin,resetMin,email }: { items: Item[]; inicioMin:number; resetMin:number; email:string }) {
  const router = useRouter();
  useEffect(()=>{const t=setTimeout(()=>window.dispatchEvent(new CustomEvent("rv:config",{detail:{inicioMin,resetMin,email}})),0);return ()=>clearTimeout(t);},[inicioMin,resetMin,email]);
  const [pendiente, empezar] = useTransition();
  const [destino, setDestino] = useState("/");

  useEffect(() => {
    avisarCarga("nav", pendiente, destino);
    return () => avisarCarga("nav", false, destino);
  }, [pendiente, destino]);

  const [open,setOpen]=useState(false);
  const [settings,setSettings]=useState(false);
  useEffect(()=>{const close=(e:KeyboardEvent)=>{if(e.key==='Escape'){setOpen(false);setSettings(false)}};window.addEventListener('keydown',close);return()=>window.removeEventListener('keydown',close)},[]);
  const adminItems=items.filter(i=>['/administracion','/contrasenas'].includes(i.href));
  const reports=items.filter(i=>!adminItems.includes(i));
  const link=(i:Item)=> (
        <a
          key={i.href}
          data-ruta={i.href.split("?")[0]}
          href={i.href}
          className={i.activo ? "activo" : ""}
          aria-current={i.activo ? "page" : undefined}
          onClick={(e) => {
            if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return; // abrir en otra pestana: normal
            e.preventDefault();
            setOpen(false);setSettings(false);
            if (i.activo) return;
            setDestino(i.href.split("?")[0]);
            guardarSeleccion();
            empezar(() => router.push(destinoGuardado(i.href)));
          }}
        >
          {i.etiqueta}
        </a>
  );
  return <nav className="nav-compact"><div className="nav-menu"><button type="button" aria-expanded={open} onClick={()=>{setOpen(!open);setSettings(false)}}>☰ Reportes</button>{open&&<div className="nav-popup">{reports.map(link)}</div>}</div><span className="nav-current">{items.find(i=>i.activo)?.etiqueta}</span>{reports.filter(i=>i.href==='/').map(i=><span key={i.href} className="nav-home">{link(i)}</span>)}{adminItems.length>0&&<div className="nav-settings"><button type="button" title="Administración" aria-label="Administración" aria-expanded={settings} onClick={()=>{setSettings(!settings);setOpen(false)}}>⚙</button>{settings&&<div className="nav-popup">{adminItems.map(link)}</div>}</div>}</nav>;

}
