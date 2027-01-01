# Domyślne modele LLM: DeepSeek V4.1 Flash + MiniMax M3.1 Flash

Dotyczy brancha `kali-toolbox`. Domyślna konfiguracja:

| Rola | Profil w ARTEX | Model na Ollamie | Format |
|---|---|---|---|
| główny (aktywny) | `deepseek-v4.1-flash` | `deepseek-v4.1-flash:cloud` | `ollama` (bez klucza) |
| zapasowy (pierwszy failover) | `minimax-m3.1-flash` | `minimax-m3.1-flash:cloud` | `ollama` (bez klucza) |

Ollama działa na osobnym serwerze. Adres tego serwera ustawiasz sam, w repo nie ma żadnego wpisanego adresu IP.

## 1. Ustaw adres Ollamy w `.env`

W `.env` (kopia `.env.example`) w sekcji „kali-toolbox” jest gotowy blok. Skopiuj go albo wpisz te wartości w miejsce pustych `ARTEX_LLM_*` z sekcji „LLM” na górze pliku, tak żeby każda zmienna była zdefiniowana tylko raz. `<ollama-host>` zamień na nazwę hosta albo IP swojego serwera Ollama:

```
ARTEX_LLM_PROVIDER=ollama
ARTEX_LLM_MODEL=deepseek-v4.1-flash:cloud
ARTEX_LLM_BASE_URL=http://<ollama-host>:11434/v1
ARTEX_LLM_PRIVATE_ENDPOINTS=<ollama-host>:11434
```

`ARTEX_LLM_PRIVATE_ENDPOINTS` jest potrzebne, gdy Ollama stoi pod prywatnym adresem (LAN). Bez tego wpisu ARTEX odmówi zapisania profilu i połączenia z takim adresem. `ANTHROPIC_API_KEY` i `OPENAI_API_KEY` zostaw puste.

Z `.env` da się ustawić tylko jeden model, czyli główny DeepSeek. MiniMax jako zapasowy siedzi w bazie (profile LLM), dlatego jest krok 3.

## 2. Uruchom ARTEX i ustaw hasło konsoli

```
docker compose -f docker-compose.yml -f docker-compose.kali.yml -f docker-compose.searxng.yml up -d --build
```

(Pliki `docker-compose.kali.yml` i `docker-compose.searxng.yml` dodawaj tylko wtedy, gdy z nich korzystasz.) Przy pierwszym wejściu na <http://localhost:8787> ustaw hasło konsoli tokenem z `docker compose logs artex | grep "Setup token"`.

## 3. Raz uruchom skrypt profili

Z katalogu ARTEX, na hoście (potrzebne `bash`, `curl`, `python3`):

```
scripts/seed-llm-profiles.sh
```

Skrypt czyta adres Ollamy z `ARTEX_LLM_BASE_URL` w `.env`. Możesz go też podać wprost:

```
scripts/seed-llm-profiles.sh --ollama-host <ollama-host>
```

O hasło konsoli zapyta bez wyświetlania go na ekranie. Można je też przekazać w `ARTEX_ADMIN_PASSWORD`. Skrypt:

1. loguje się jako `ARTEX`,
2. tworzy albo aktualizuje profil `deepseek-v4.1-flash` i ustawia go jako aktywny,
3. tworzy albo aktualizuje profil `minimax-m3.1-flash` z wyższym priorytetem niż pozostałe profile, więc jest pierwszym zapasem,
4. włącza failover (`llm_pool_enabled`),
5. wypisuje kolejność failoveru.

Można go uruchamiać wielokrotnie: profile o tych nazwach są aktualizowane, a nie dublowane, a ich pozostałe ustawienia (limity, ceny, ponowienia, timeouty) zostają bez zmian. Inne profile, które już masz, nie są usuwane. Jeśli któryś z nich ma być poza failoverem, zaznacz to w panelu. Gdy zmienisz adres Ollamy, popraw `.env`, zrestartuj ARTEX i uruchom skrypt ponownie, podając nowy adres.

Pozostałe opcje: `scripts/seed-llm-profiles.sh --help` (m.in. `--ollama-port`, `--base-url`, `--primary-model`, `--backup-model`, `--url`, gdy panel nie jest na `http://127.0.0.1:8787`).

## 4. Sprawdź w panelu

W **System → LLM** powinny być dwa profile: `deepseek-v4.1-flash` jako aktywny i `minimax-m3.1-flash` jako zapasowy, a przełącznik failoveru (puli LLM) powinien być włączony. Przy każdym profilu użyj testu połączenia. Jeśli Ollama wymaga zalogowania do modeli `cloud` (`ollama signin` na serwerze Ollamy), zrób to tam.

## Uwagi

- **Równoległość:** przy Ollama Pro ustaw liczbę workerów na 2 (System → Settings, „workers”; domyślnie 3), żeby nie przekraczać limitów równoległych zapytań w chmurze Ollamy.
- **MiniMax i narzędzia:** nie sprawdzaliśmy niezależnie, czy `minimax-m3.1-flash` poprawnie wywołuje narzędzia (tool calling) w ARTEX. Przy pierwszym zadaniu, w którym zadziała failover, sprawdź w logach, czy agent wywołuje narzędzia, a nie tylko opisuje je tekstem.
- **Kolejność:** aktywny profil zawsze jest pierwszy w łańcuchu failoveru, niezależnie od priorytetu. Priorytet ustala kolejność pozostałych.
- Modele `cloud` są liczone po stronie Ollama Cloud przez Twój serwer Ollamy, więc to ten serwer potrzebuje dostępu do internetu, a nie ARTEX.
