#!/usr/bin/env python3
"""Aviso a Mati por el bot de Jarvis Semillero: python3 avisar.py "texto". Usa las credenciales que ya están en el
servidor para el cron del gestor. Nunca hace fallar al que lo llama."""
import sys, urllib.parse, urllib.request

try:
    env = {}
    for linea in open("/opt/gestor-precios/.env", encoding="utf-8"):
        if "=" in linea and not linea.startswith("#"):
            k, v = linea.strip().split("=", 1)
            env[k.strip()] = v.strip().strip('"').strip("'")
    datos = urllib.parse.urlencode({"chat_id": env["TELEGRAM_CHAT_ID"], "text": sys.argv[1]}).encode()
    urllib.request.urlopen(f"https://api.telegram.org/bot{env['TELEGRAM_BOT_TOKEN']}/sendMessage", datos, timeout=20)
    print("aviso enviado")
except Exception as e:  # sin el detalle: la dirección lleva el token
    print(f"no se pudo avisar: {type(e).__name__}")
