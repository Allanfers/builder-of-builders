"""Sobe o simulador da Azure dos testes como serviço. Reiniciar o pod volta ao estado inicial."""
import threading

from simulador import arm

nuvem = arm.Nuvem()
arm.semear(nuvem, "agw-portal-tst-brs-001")
arm.servidor(nuvem, 8000, "0.0.0.0")
print("simulador no ar", flush=True)
threading.Event().wait()
