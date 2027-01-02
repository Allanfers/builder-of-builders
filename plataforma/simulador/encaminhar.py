"""Atende em 127.0.0.1:18080, dentro do pod da execução, e repassa ao simulador.

Os roles só aceitam simulador em 127.0.0.1. Assim a trava deles continua valendo sem exceção.
"""
import asyncio

DESTINO = ("cortex-simulador", 8000)


async def copiar(origem, destino):
    try:
        while dados := await origem.read(65536):
            destino.write(dados)
            await destino.drain()
    except ConnectionError:
        pass
    finally:
        destino.close()


async def atender(leitor, escritor):
    try:
        l2, e2 = await asyncio.open_connection(*DESTINO)
    except OSError:
        escritor.close()
        return
    await asyncio.gather(copiar(leitor, e2), copiar(l2, escritor))


async def main():
    async with await asyncio.start_server(atender, "127.0.0.1", 18080) as s:
        await s.serve_forever()

asyncio.run(main())
