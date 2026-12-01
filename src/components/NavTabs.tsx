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

  return (
    <nav>
      {items.map((i) => (
        <a
          key={i.href}
          data-ruta={i.href.split("?")[0]}
          href={i.href}
          className={i.activo ? "activo" : ""}
          aria-current={i.activo ? "page" : undefined}
          onClick={(e) => {
            if (e.metaKey || e.ctrlKey || e.shiftKey || e.altKey || e.button !== 0) return; // abrir en otra pestana: normal
            e.preventDefault();
            if (i.activo) return;
            setDestino(i.href.split("?")[0]);
            guardarSeleccion();
            empezar(() => router.push(destinoGuardado(i.href)));
          }}
        >
          {i.etiqueta}
        </a>
      ))}
    </nav>
  );
}
