"use client";
import {useEffect} from "react";
import {usePathname} from "next/navigation";
export function Inactividad(){
 const path=usePathname();
 useEffect(()=>{
  if(path==="/" || path==="/login" || path==="/sin-acceso") return;
  let ultimo=Date.now(); let timer: ReturnType<typeof setTimeout>;
  const revisar=()=>{clearTimeout(timer);const restante=300000-(Date.now()-ultimo);if(restante<=0) window.location.replace("/");else timer=setTimeout(revisar,restante);};
  const actividad=()=>{ultimo=Date.now();revisar();};
  const eventos=["pointermove","pointerdown","keydown","touchstart","scroll"];
  eventos.forEach(e=>window.addEventListener(e,actividad,{passive:true,capture:true}));
  document.addEventListener("visibilitychange",revisar); revisar();
  return ()=>{clearTimeout(timer);eventos.forEach(e=>window.removeEventListener(e,actividad,true));document.removeEventListener("visibilitychange",revisar);};
 },[path]);return null;
}
