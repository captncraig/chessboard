# Board entry point. Installed once over USB; never replaced over the air.
import asyncio
import loader

asyncio.run(loader.Loader().run())
