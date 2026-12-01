"use client";
import {useEffect} from "react";
import {usePathname, useRouter} from "next/navigation";

const rutas = new Set(["/", "/dia", "/mes", "/anio", "/indicadores", "/pareto"]);
const prefijo = "rv:filtros:";
const reloj = "rv:actividad";
const cinco = 5 * 60_000, veinte = 20 * 60_000;
function limpiar(){
 for (const k of Object.keys(sessionStorage)) if(k.startsWith(prefijo)) sessionStorage.removeItem(k);
}
export function guardarSeleccion(){try{if(rutas.has(location.pathname))sessionStorage.setItem(prefijo+location.pathname,location.search);}catch{}}
export function destinoGuardado(href:string){
 const u = new URL(href, location.origin);
 if(u.origin !== location.origin || !rutas.has(u.pathname)) return href;
 try {
  if(Date.now()-Number(sessionStorage.getItem(reloj)||Date.now()) >= veinte) {limpiar(); return u.pathname;}
  const q=sessionStorage.getItem(prefijo+u.pathname);
  return u.pathname+(q||"");
 } catch {return href;}
}
export function Inactividad(){
 const path=usePathname(); const router=useRouter();
 useEffect(()=>{
  if(path==="/login" || path==="/sin-acceso") {try{limpiar();sessionStorage.removeItem(reloj);}catch{} return;}
  let ultimo=Date.now(), reiniciado=false;
  try {ultimo=Number(sessionStorage.getItem(reloj))||ultimo; sessionStorage.setItem(reloj,String(ultimo));}catch{}
  let timer:ReturnType<typeof setTimeout>;
  const revisar=()=>{
   clearTimeout(timer);
   const transcurrido=Date.now()-ultimo;
   if(transcurrido>=veinte && !reiniciado){
    reiniciado=true;
    try{limpiar();sessionStorage.setItem(reloj,String(Date.now()));}catch{}
    window.location.replace("/"); return;
   }
   if(transcurrido>=cinco && location.pathname!=="/"){window.location.replace(destinoGuardado("/"));return;}
   if(!reiniciado) timer=setTimeout(revisar, Math.max(50,(transcurrido<cinco?cinco:veinte)-transcurrido));
  };
  const actividad=(e:Event)=>{
   if(!e.isTrusted)return;
   if(Date.now()-ultimo>=veinte){revisar();return;}
   ultimo=Date.now();reiniciado=false;try{sessionStorage.setItem(reloj,String(ultimo));}catch{} revisar();
  };
  const guardar=()=>{if(rutas.has(location.pathname)&&Date.now()-ultimo<veinte)try{sessionStorage.setItem(prefijo+location.pathname,location.search);}catch{}};
  const click=(e:MouseEvent)=>{
   if(e.defaultPrevented||e.button!==0||e.ctrlKey||e.metaKey||e.shiftKey||e.altKey)return;
   const a=(e.target as Element)?.closest?.(".dash-links a");if(!a)return;
   const href=a.getAttribute("href");if(!href)return;
   e.preventDefault();guardar();router.push(destinoGuardado(href));
  };
  const eventos=["pointermove","pointerdown","keydown","touchstart","wheel"];
  eventos.forEach(e=>window.addEventListener(e,actividad,{passive:true,capture:true}));
  document.addEventListener("visibilitychange",revisar);
  document.addEventListener("click",click);
  // Next actualiza la URL al confirmar cada filtro, incluso sin cambiar de ruta.
  const monitor=setInterval(guardar,200);
  guardar();revisar();
  return ()=>{clearTimeout(timer);clearInterval(monitor);eventos.forEach(e=>window.removeEventListener(e,actividad,true));document.removeEventListener("visibilitychange",revisar);document.removeEventListener("click",click);};
 },[path,router]);return null;
}
