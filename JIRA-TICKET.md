# DEVOPS-207 · Todo App'i Ansible ve Docker ile EC2'lere yayınla 

| Alan               | Değer                                                                                                                                                                                                        |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| **Tür**     | Epic                                                                                                                                                                                                          |
| **Proje**    | DEVOPS                                                                                                                                                                                                        |
| **Reporter** | Proje Yöneticisi                                                                                                                                                                                             |
| **Assignee** | DevOps Team (sen)                                                                                                                                                                                             |
| **Öncelik** | High                                                                                                                                                                                                          |
| **Sprint**   | Gün 1: DEVOPS-207-1 … 207-6 · Gün 2: DEVOPS-207-7 … 207-9                                                                                                                                                |
| **Labels**   | `ansible` `docker` `aws` `postgresql` `nodejs` `react`                                                                                                                                            |
| **Ekler**    | [ansible.png](ansible.png) (mimari), [todo_web.png](todo_web.png) (beklenen sayfa), [developer_notes.txt](student_files/developer_notes.txt), [todo-app-pern/](student_files/todo-app-pern/) (developer'ın kodu) |

---

## Özet

Fullstack ekibi bir Todo uygulaması (PERN: **P**ostgreSQL + **E**xpress/**N**ode.js + **R**eact) yazdı ve kodu DevOps ekibine teslim etti. Bu Epic'te uygulamayı AWS'de üç ayrı EC2'ye, her bileşeni ayrı bir Docker container'ında olacak şekilde yayınlıyoruz. Her adım **control node'dan Ansible ile** yapılacak. Worker'lara elle kurulum yapılmayacak.

Proje yöneticisi aynı işi **üç farklı playbook yapısıyla** istiyor:

- **1. grup:** Her worker için ayrı playbook (Gün 1)
- **2. grup:** Rol kullanmadan tek playbook (Gün 2)
- **3. grup:** Rollerle tek playbook (Gün 2)

## Mimari ve trafik akışı

![Mimari](ansible.png)

> [!NOTE]
> Resimdekinden iki farkımız var: Control node'un IAM rolü "EC2 Full Access" **değil**, sadece EC2 listesini okuyabilir. Inventory **static değil, dynamic** olacak.

| Bileşen              | Port | Kim bağlanıyor?                       | Nereden?     |
| --------------------- | ---- | --------------------------------------- | ------------ |
| PostgreSQL            | 5432 | Node.js container'ı                    | VPC içinden |
| Node.js (Express API) | 5000 | **Kullanıcının tarayıcısı** | İnternetten |
| React                 | 3000 | Kullanıcının tarayıcısı           | İnternetten |

> [!IMPORTANT]
> React kodu React sunucusunda değil, **kullanıcının tarayıcısında** çalışır. API'ye giden `fetch()` isteği tarayıcıdan çıkar. React'in `.env` dosyasına yazacağın API adresi bu yüzden tarayıcının ulaşabileceği bir adres olmalı. Node.js → PostgreSQL trafiği ise VPC'nin içinde kalmalı. `.env` dosyalarını ve security group'ları bu iki cümle belirliyor.

## Genel kurallar

- Developer'ın koduna (`app.js`, `db.js`, `src/`, `init.sql`) **dokunulmaz**. Senin işin kodun etrafındaki her şey: sunucu, Docker, `.env`, otomasyon. Kodda bir hata görürsen kendin düzeltmiyorsun, developer'a bildiriyorsun.
- Bütün işlemler **control node'dan** yapılır. Worker'lara SSH ile girip paket kurmak ya da `docker run` çalıştırmak yasak. Kontrol için girmek serbest.
- Hiçbir şifre repoda **düz metin** olarak durmaz.
- Developer'ın notunu ([developer_notes.txt](student_files/developer_notes.txt)) oku. `.env` dosyalarının neden önemli olduğunu orada anlatıyor.

## Bitince repo yapısı

Bütün iş senin GitHub reponda (`todo-app-ansible`) durur. Control node'da `~/todo-app-ansible`.

```text
todo-app-ansible/
├── todo-app-pern/                # developer'ın kodu, dokunulmaz
├── ansible.cfg                   # 207-3
├── inventory_aws_ec2.yml         # 207-3
├── ansible-project/
│   ├── postgres/   Dockerfile, init.sql            # 207-4
│   ├── nodejs/     server kodu, Dockerfile, .env   # 207-4
│   └── react/      client kodu, Dockerfile, .env   # 207-4
├── secret.yml                    # 207-5 (vault ile şifreli)
├── docker_postgre.yml            # 207-5 ┐
├── docker_nodejs.yml             # 207-5 ├ 1. grup
├── docker_react.yml              # 207-5 ┘
├── .gitignore                    # 207-6
├── templates/  server.env.j2, client.env.j2        # 207-7
├── docker_project.yml            # 207-7 (2. grup)
├── roles/  docker/, postgre/, nodejs/, react/      # 207-8
├── play-role.yml                 # 207-8 (3. grup)
├── requirements.yml              # 207-8
└── play-newrole.yml              # 207-8 (Galaxy rolüyle)
```

## İsimlendirme sözleşmesi

Ekipte herkes aynı isimleri kullanır. Kontrol komutları bu isimlere göre yazıldı.

| Bileşen           | Ansible grubu           | Worker'daki klasör           | Image                 | Container      | Port          |
| ------------------ | ----------------------- | ----------------------------- | --------------------- | -------------- | ------------- |
| PostgreSQL         | `_ansible_postgresql` | `/home/ec2-user/postgresql` | `clarusway/postgre` | `cw_postgre` | `5432:5432` |
| Node.js            | `_ansible_nodejs`     | `/home/ec2-user/nodejs`     | `clarusway/nodejs`  | `cw_nodejs`  | `5000:5000` |
| React              | `_ansible_react`      | `/home/ec2-user/react`      | `clarusway/react`   | `cw_react`   | `3000:3000` |
| Bütün worker'lar | `_development`        |                               |                       |                |               |

---

## DEVOPS-207-1 · Altyapı: 4 EC2, security group'lar ve IAM rolü

**Sprint:** Gün 1 · **Story Points:** 2

> DevOps engineer olarak projenin sunucularını tek komutla ve her seferinde aynı şekilde açmak istiyorum, çünkü yarın aynı ortamı yeniden kuracağız ve konsolda bir ayarı unutmak kolay.

### Açıklama

Altyapı Terraform ile açılır. **Terraform dosyalarını eğitmen verecek.** Senin işin dosyaları kendi hesabına göre ayarlamak, çalıştırmak ve açılan kaynakların aşağıdaki gereksinimleri karşıladığını kontrol etmek.

**Sunucular** (hepsi Red Hat Enterprise Linux 9, varsayılan kullanıcı `ec2-user`, region `us-east-1`):

| `Name` tag'i         | Görev                             | Instance type  | `stack` tag'i     | `environment` tag'i |
| ---------------------- | ---------------------------------- | -------------- | ------------------- | --------------------- |
| `ansible_control`    | Ansible'ın çalıştığı makine | `t3a.medium` | `ansible_project` | yok                   |
| `ansible_postgresql` | PostgreSQL container'ı            | `t3a.small`  | `ansible_project` | `development`       |
| `ansible_nodejs`     | Node.js container'ı               | `t3a.small`  | `ansible_project` | `development`       |
| `ansible_react`      | React container'ı                 | `t3a.medium` | `ansible_project` | `development`       |

**Security group'lar:** Her sunucunun kendi SG'si olacak. Kural: **en az yetki**, yani sadece o rolün ihtiyaç duyduğu portlar açık. Giden trafik (egress) dördünde de serbest.

| Security group                    | Bağlı sunucu         | Port | Kaynak                     | Neden                                                |
| --------------------------------- | ---------------------- | ---- | -------------------------- | ---------------------------------------------------- |
| `project-207-control-<user>`    | `ansible_control`    | 22   | `0.0.0.0/0`              | Kendi bilgisayarından SSH                           |
| `project-207-postgresql-<user>` | `ansible_postgresql` | 22   | `0.0.0.0/0`              | Ansible'ın SSH bağlantısı                        |
|                                   |                        | 5432 | **Node.js'in SG'si** | Veritabanına sadece Node.js container'ı bağlanır |
| `project-207-nodejs-<user>`     | `ansible_nodejs`     | 22   | `0.0.0.0/0`              | Ansible'ın SSH bağlantısı                        |
|                                   |                        | 5000 | `0.0.0.0/0`              | API'yi kullanıcının tarayıcısı çağırıyor   |
| `project-207-react-<user>`      | `ansible_react`      | 22   | `0.0.0.0/0`              | Ansible'ın SSH bağlantısı                        |
|                                   |                        | 3000 | `0.0.0.0/0`              | Web sayfası                                         |
|                                   |                        | 80   | `0.0.0.0/0`              | HTTP (README istiyor, şu an kullanılmıyor)        |

- **5432'nin kaynağı IP değil SG (SG referansı):** "Bu SG'ye bağlı makineler girebilir." Node.js makinesi yeniden açılıp IP'si değişse de kural çalışır.
- **`<user>`:** `myvars.auto.tfvars`'taki `user` değişkeni. Aynı AWS hesabında çalışan öğrencilerin SG adları çakışmasın.

**IAM:** Control node'a bir IAM rolü (instance profile) takılır. Rolün tek izni `ec2:DescribeInstances`. Dynamic inventory sadece EC2 listesini okumak zorunda. Control node makine açıp kapatamamalı, access key de tutmamalı.

### Sub-task'lar

- [ ] Eğitmenin verdiği [Solution/terraform/](Solution/terraform/) klasörünü kendi bilgisayarına al.
- [ ] `myvars.auto.tfvars`'ı doldur: `mykey` (key pair adın, `.pem` olmadan), `user` (adın; aynı hesapta isim çakışmasını önler).
- [ ] `terraform init` ve `terraform apply` çalıştır.
- [ ] `terraform output` çıktısını kaydet: SSH komutu, private ve public IP'ler.
- [ ] AWS konsolunda SG kurallarını yukarıdaki tabloyla karşılaştır.

### Acceptance Criteria

- [X] `terraform apply` → `Apply complete! Resources: 11 added` (4 SG, IAM rolü, policy, instance profile, 4 EC2).
- [ ] EC2 konsolunda `stack = ansible_project` filtresiyle 4 instance `running`.
- [ ] postgresql SG'sinde 5432 kuralının kaynağı bir `sg-...` ID'si (Node.js'in SG'si), `0.0.0.0/0` değil.
- [ ] Control'ün IAM rolünde `ec2:DescribeInstances` dışında izin yok.
- [ ] Kendi bilgisayarından `psql -h <postgresql_public_ip> -U postgres` **bağlanamıyor** (zaman aşımı). Beklenen sonuç bu.

---

## DEVOPS-207-2 · Control node'u hazırla ve kodu GitHub'dan al

**Sprint:** Gün 1 · **Story Points:** 1

> DevOps engineer olarak Ansible'ın kurulu olduğu bir control node'da, developer'ın koduyla çalışmak istiyorum, çünkü bütün otomasyon buradan çalışacak.

### Açıklama

Control node açılışta kendini kurar: Python 3.11 venv'inde (`/opt/ansible`) `ansible 11` ve dynamic inventory'nin ihtiyacı olan `boto3`. Kurulum bitince `/var/log/control-setup.done` dosyası oluşur.

Developer'ın kodu GitHub'dan gelir. Senin yazdığın her şey de aynı repoya gider. Control node her an silinebilecek bir makine olarak düşünülmeli.

### Sub-task'lar

- [ ] (Dersten önce) GitHub'da **public** bir repo aç: `todo-app-ansible`. İçine `student_files/todo-app-pern/` klasörünü koy ve push et.
- [ ] Key pair'in `.pem` dosyasını control node'un `~/.ssh/` klasörüne kopyala ve control'e bağlan.
- [ ] Control'de key'in iznini sadece sahibinin okuyabileceği şekilde ayarla.
- [ ] Ansible kurulumunun bittiğini doğrula.
- [ ] Repoyu control'e klonla ve `git` kullanıcı adını/e-postasını ayarla.

### Acceptance Criteria

- [ ] `ls -l ~/.ssh/<key>.pem` → `-r--------`
- [ ] `cat /var/log/control-setup.done` → `ansible [core 2.18.x]` ile başlıyor.
- [ ] `/opt/ansible/bin/python -c "import boto3; print('boto3 OK')"` → `boto3 OK`
- [ ] `ls ~/todo-app-ansible/todo-app-pern` → `client  database  README.md  server`

---

## DEVOPS-207-3 · `ansible.cfg` ve dynamic inventory

**Sprint:** Gün 1 · **Story Points:** 2

> DevOps engineer olarak sunucu listesinin AWS'den otomatik okunmasını istiyorum, çünkü sunucular yeniden açıldığında IP'ler değişecek ve elle tutulan liste hemen eskiyecek.

### Açıklama

Bütün Ansible komutları repo kökünden (`~/todo-app-ansible`) çalışır. `ansible.cfg` de orada durur, projeyle birlikte versiyonlanır.

### Sub-task'lar

**`ansible.cfg`** (repo kökünde), `[defaults]` altında:

- [X] Envanter dosyası: `inventory_aws_ec2.yml`
- [X] Private key: control'deki `.pem` dosyan
- [X] Uzak kullanıcı: `ec2-user`
- [X] Host key kontrolü kapalı (makineler her açılışta yeni host key'le geliyor)
- [X] Python interpreter uyarısı basılmasın (`auto_silent`)
- [X] Retry dosyası oluşturulmasın

**`inventory_aws_ec2.yml`:**

- [X] Plugin: `amazon.aws.aws_ec2` (tam adıyla). Dosya adı `aws_ec2.yml` ile bitmek zorunda.
- [X] Region: `us-east-1`
- [X] Filtre: sadece `stack=ansible_project` tag'li ve `running` durumdaki instance'lar
- [X] Host adları `Name` tag'inden gelsin (`ansible_postgresql` gibi)
- [X] Gruplar `Name` ve `environment` tag'lerinden üretilsin (`keyed_groups`). Prefix verme: plugin grup adlarının başına `_` koyar (`_ansible_postgresql`, `_development`). Böylece grup adı ile host adı çakışmaz.
- [X] Ansible sunuculara **private IP** üzerinden bağlansın (`compose` ile `ansible_host`). Control ve worker'lar aynı VPC'de.

### Acceptance Criteria

- [X] `ansible-inventory --graph` çıktısında şu gruplar var (sıra farklı olabilir):

  ```text
  @_ansible_control:   ansible_control
  @_ansible_postgresql: ansible_postgresql
  @_ansible_nodejs:    ansible_nodejs
  @_ansible_react:     ansible_react
  @_development:       ansible_nodejs, ansible_postgresql, ansible_react
  ```
- [X] `_development` grubunda `ansible_control` **yok**.
- [X] `ansible all -m ansible.builtin.ping` → 4 × `SUCCESS`, `"ping": "pong"`
- [X] `ansible-inventory --host ansible_nodejs` çıktısında `private_ip_address` ve `public_ip_address` görünüyor.

---

## DEVOPS-207-4 · Uygulamayı container'a hazırla: Dockerfile'lar ve `.env`'ler

**Sprint:** Gün 1 · **Story Points:** 3

> DevOps engineer olarak her bileşenin kendi Dockerfile'ı ve doğru bağlantı bilgileriyle bir klasörde durmasını istiyorum, çünkü image'lar worker'ların üzerinde bu klasörlerden build edilecek.

### Açıklama

Registry (Docker Hub, ECR) kullanılmıyor. Akış: control'deki `ansible-project/<bileşen>/` → Ansible ile worker'a kopyalanır → image worker'da build edilir → container worker'da çalışır.

`todo-app-pern/` developer'ın kodu, ona dokunmuyoruz. `ansible-project/` senin çalışma alanın: kodun bir kopyası + senin eklediğin Dockerfile'lar ve doldurduğun `.env`'ler.

### Sub-task'lar

**Çalışma alanı**

- [X] `ansible-project/postgres`, `ansible-project/nodejs`, `ansible-project/react` klasörlerini oluştur.
- [X] `database/init.sql` → `postgres/`, `server/` içeriği → `nodejs/`, `client/` içeriği → `react/`. Gizli dosyalar (`.env`, `.gitignore`) da kopyalanmalı.

**`ansible-project/postgres/Dockerfile`**

- [X] Base image: resmi `postgres` image'ı, **sürümü sabit: `17`**. `latest` ya da etiketsiz `FROM postgres` kabul edilmez. 18 ve sonrası volume'un farklı bir yola bağlanmasını bekliyor ve 207-5'teki volume ile container açılmıyor.
- [X] `init.sql` image'ın ilk açılışta çalıştırdığı klasöre konur (`/docker-entrypoint-initdb.d/`).
- [X] Port 5432.

**`ansible-project/nodejs/Dockerfile`**

- [ ] Base image: `node:14`
- [ ] Önce sadece `package*.json` kopyalanıp bağımlılıklar kurulur, kod ondan sonra kopyalanır (layer cache).
- [ ] Port 5000.
- [ ] ⚠️ Başlatma komutunu belirlerken `package.json`'daki `start` script'ine bak: çalıştırdığı araç kurulu mu, çalıştırdığı dosya projede var mı? Uygulamanın giriş dosyasını kendin bul.

**`ansible-project/react/Dockerfile`**

- [ ] Base image: `node:14`
- [ ] ⚠️ Projede hangi lock dosyası var (`package-lock.json` mı, `yarn.lock` mı)? Paket yöneticisini ona göre seç. Önce bağımlılık dosyaları, sonra kod.
- [ ] Development sunucusu ile çalışır (`start` script'i), port 3000.

**`ansible-project/nodejs/.env`**: `server/db.js` ve `server/app.js` bu değişkenleri okuyor.

- [ ] `SERVER_PORT`: 5000
- [ ] `DB_USER`: `postgres` (developer notu: ayrı kullanıcı gerekmiyor)
- [ ] `DB_PASSWORD`: 207-5'te vault'a koyacağın şifrenin **aynısı**
- [ ] `DB_NAME`: ⚠️ Projede iki SQL dosyası var (`database/init.sql` ve `server/database.sql`). Container'da hangisi çalışıyor? Veritabanı adını oradan al.
- [ ] `DB_HOST`: PostgreSQL sunucusunun IP'si. Private mı public mi? "Mimari ve trafik akışı" bölümünü tekrar oku.
- [ ] `DB_PORT`: 5432

**`ansible-project/react/.env`**

- [ ] `REACT_APP_BASE_URL`: Node.js API'sinin adresi, `http://<IP>:5000/` biçiminde. Private mı public mi? Yine "Mimari ve trafik akışı".
- [ ] ⚠️ `client/src/components/ListTodo.js`'e bak: kod bu adresin sonuna doğrudan `todos` ekliyor. Adres neyle bitmeli?

> [!NOTE]
> `REACT_APP_` ile başlayan değişkenler **build sırasında** JavaScript'in içine yazılır. React `.env`'sini değiştirirsen image'ı yeniden build etmen gerekir. Çalışan container'da değiştirmek işe yaramaz.

### Acceptance Criteria

- [ ] `ls -a ansible-project/nodejs` → `Dockerfile`, `.env`, `app.js`, `db.js`, `package.json` …
- [ ] `ls -a ansible-project/react` → `Dockerfile`, `.env`, `package.json`, `yarn.lock`, `src/`, `public/` …
- [ ] `ls ansible-project/postgres` → `Dockerfile  init.sql`
- [ ] Postgres Dockerfile'ının `FROM` satırında sürüm etiketi var.
- [ ] `todo-app-pern/` altında `git status` değişiklik göstermiyor.

---

## DEVOPS-207-5 · 1. grup: Her worker için ayrı playbook

**Sprint:** Gün 1 · **Story Points:** 5

> DevOps engineer olarak her bileşeni kendi playbook'uyla tek komutta kurmak istiyorum. Boş bir RHEL sunucusu, şifresi korunan ve çalışan bir container'a dönüşmeli.

### Açıklama

Üç playbook yazılacak: `docker_postgre.yml`, `docker_nodejs.yml`, `docker_react.yml`. Her biri iki bölümden oluşur:

- **Docker kurulumu:** Üç playbook'ta aynı. Docker'ın [resmi RHEL kurulum adımlarını](https://docs.docker.com/engine/install/rhel/) Ansible modüllerine çevir.
- **Container:** Dosyaları kopyala → eski container ve image'ı sil → image'ı build et → container'ı çalıştır.

Eski image'ı neden siliyoruz: `community.docker.docker_image` aynı adla bir image varsa yeniden build etmez. Kod değişse bile eski image'la devam edilir. (Bunun daha iyi bir yolu 207-9'da.)

### Sub-task'lar

**Vault**

- [ ] `ansible-vault create secret.yml` ile şifreli bir değişken dosyası oluştur. Tek değişken: `db_password`. Değeri `nodejs/.env`'deki `DB_PASSWORD` ile aynı.
- [ ] Vault şifresini bir yere not et (şifre yöneticisi). Gün 2'de aynı dosyayı açacaksın.

**Docker kurulumu** (her playbook'ta, `become: true`)

- [ ] Docker ile çakışan eski paketleri kaldır: `docker`, `docker-client`, `docker-client-latest`, `docker-common`, `docker-latest`, `docker-latest-logrotate`, `docker-logrotate`, `docker-engine`, `podman`, `runc`.
- [ ] Docker CE reposunu ekle: `https://download.docker.com/linux/rhel/docker-ce.repo` → `/etc/yum.repos.d/docker-ce.repo`
- [ ] `docker-ce` ve `python3-requests` paketlerini kur. (`community.docker` modülleri worker'da `requests` kütüphanesini istiyor.)
- [ ] Docker servisini başlat ve açılışta başlayacak şekilde ayarla.
- [ ] `ec2-user`'ı `docker` grubuna ekle. Kullanıcının mevcut grupları silinmemeli.
- [ ] `docker version` çıktısını ekrana bas. Bu task hiçbir şey değiştirmediği için `changed` olarak raporlanmamalı.

**Container bölümü** (isimler için "İsimlendirme sözleşmesi" tablosu)

- [X] `ansible-project/<bileşen>/` klasörünün **içeriğini** worker'daki klasöre kopyala. Kaynak yolu mutlak yol olmasın, `{{ playbook_dir }}` ile yaz: repo nereye klonlanırsa çalışsın.
- [ ] Eski container'ı (beklemeden) ve eski image'ı sil.
- [ ] Image'ı worker'daki klasörden build et.
- [ ] Container'ı çalıştır: port yayını ve `restart_policy: always` (sunucu yeniden başlayınca container geri gelsin).

**PostgreSQL'e özel** (`docker_postgre.yml`)

- [ ] `hosts: _ansible_postgresql`, `vars_files` ile `secret.yml`
- [ ] Şifre container'a `POSTGRES_PASSWORD` ortam değişkeniyle, vault'taki `db_password`'dan verilir. Playbook'ta düz metin şifre yok.
- [ ] Veri için volume: sunucudaki `/db-data` → container'daki `/var/lib/postgresql/data`
- [ ] Container bilgisini `debug` ile ekrana basma. Çıktıda şifre görünür.

**Node.js ve React** (`docker_nodejs.yml`, `docker_react.yml`)

- [ ] `hosts: _ansible_nodejs` / `_ansible_react`. Bu playbook'lar vault kullanmıyor.

**Çalıştırma sırası:** PostgreSQL → Node.js → React.

### Acceptance Criteria

- [X] `ansible-playbook docker_postgre.yml --ask-vault-pass` → `PLAY RECAP`'te `failed=0`
- [X] `cat secret.yml` → `$ANSIBLE_VAULT;1.1;AES256` ile başlıyor, şifre okunmuyor.
- [ ] `ansible _ansible_postgresql -b -m ansible.builtin.command -a "docker exec cw_postgre psql -U postgres -d clarustodo -c '\dt'"` → `todo` tablosu listede.
- [ ] `ansible-playbook docker_nodejs.yml` → `failed=0`
- [ ] API veritabanına yazıyor:

  ```bash
  curl http://<NODEJS_PUBLIC_IP>:5000/todos                     # []
  curl -X POST -H "Content-Type: application/json" \
       -d '{"description":"ilk görev"}' http://<NODEJS_PUBLIC_IP>:5000/todos
  curl http://<NODEJS_PUBLIC_IP>:5000/todos                     # [{"todo_id":1,"description":"ilk görev"}]
  ```
- [X] `ansible-playbook docker_react.yml` → `failed=0`. `docker logs cw_react` → `You can now view client in the browser.`
- [ ] Tarayıcıda `http://<REACT_PUBLIC_IP>:3000` → sayfa [todo_web.png](todo_web.png) gibi görünüyor, "ilk görev" listede.
- [ ] Sayfadan kayıt eklenebiliyor, düzenlenebiliyor (Edit) ve silinebiliyor (Delete). `SELECT * FROM todo;` çıktısı sayfadaki listeyle aynı.
- [ ] `docker_postgre.yml` ikinci kez çalıştırıldığında kayıtlar **silinmiyor**.

> [!TIP]
> Playbook yeşil bitti ama `curl` cevap vermeden bekliyorsa ilk iş `docker logs cw_nodejs`. Uygulama veritabanı hatasında isteğe cevap dönmüyor, hatayı sadece log'a yazıyor.

---

## DEVOPS-207-6 · İşi GitHub'a kaydet (şifreler hariç)

**Sprint:** Gün 1 · **Story Points:** 1

> DevOps engineer olarak bu akşam sunucular silindiğinde yazdığım hiçbir şeyin kaybolmamasını istiyorum, ama hiçbir şifre de GitHub'a gitmemeli.

### Açıklama

Repo public. `nodejs/.env`'de düz metin DB şifresi ve bugünün IP'leri var: repoya girmez. `secret.yml` şifreli olduğu için repoya girebilir. Vault şifresi hiçbir dosyada durmaz.

### Sub-task'lar

- [ ] Repo köküne `.gitignore` ekle: `ansible-project/` altındaki bütün `.env` dosyaları dışarıda kalsın.
- [ ] `git add` → `git status` ile kontrol → `commit` → `push` (GitHub şifresi değil, Personal Access Token).

### Acceptance Criteria

- [ ] `git status` listesinde hiçbir `.env` yok.
- [ ] GitHub'daki repoda şunlar var: `ansible.cfg`, `inventory_aws_ec2.yml`, `secret.yml` (içi şifreli), 3 playbook, `ansible-project/` (Dockerfile'larla, `.env`'siz).
- [ ] `git ls-files | grep '\.env$'` → sonuç yok.

### Gün 1 kapanışı

- [ ] **Önce push, sonra destroy.** Kendi bilgisayarında `terraform destroy` → `Destroy complete!`
- [ ] EC2 konsolunda `stack = ansible_project` filtresiyle `running` ya da `stopped` instance kalmadı.

---

## DEVOPS-207-7 · 2. grup: Rolsüz tek playbook ve `.env` template'leri

**Sprint:** Gün 2 · **Story Points:** 5

> DevOps engineer olarak yeni bir ortamı (test, production) **hiçbir dosyayı elle değiştirmeden** kurmak istiyorum, çünkü IP'leri her seferinde `terraform output`'tan kopyalayan biri bir gün yanlış kopyalayacak.

### Açıklama

Dün akşam sunucular silindi. Bu sabah yeniden açıldılar ve bütün IP'ler değişti. `.env`'ler bilerek repoda yok. `.env`'de iki tür bilgi var:

- **Ortama göre değişen değer (IP'ler):** Ansible bunları zaten biliyor, `aws_ec2` plugin'i her host için `private_ip_address` ve `public_ip_address` getiriyor.
- **Sır (DB şifresi):** Vault'ta duruyor.

`.env`'leri artık **Ansible template ile üretecek**. Ayrıca dün üç dosyada tekrar eden Docker task'ları tek yere inecek.

### Sub-task'lar

**Ortamı geri getir**

- [ ] `terraform apply`, key'i control'e kopyala, repoyu klonla.
- [ ] `ansible-inventory --graph` ile grupların dünküyle aynı olduğunu, `--host` ile IP'lerin değiştiğini gör.
- [ ] Dünkü `docker_nodejs.yml`'i **hiç değiştirmeden** çalıştır. Playbook yeşil bitecek ama API cevap vermeyecek. `docker logs cw_nodejs`'te nedenini bul ve not al.

**Template'ler** (`templates/` klasörü)

- [ ] `templates/server.env.j2`: dünkü `nodejs/.env`'nin anahtarları. İlk satırda `{{ ansible_managed }}` yorumu.
  - `DB_PASSWORD` → vault'taki `db_password`
  - `DB_HOST` → PostgreSQL host'unun IP'si, envanterden (`groups` ve `hostvars` ile). Host adı template'e sabit yazılmaz, grubun ilk host'u alınır.
- [ ] `templates/client.env.j2`: `REACT_APP_BASE_URL` → Node.js host'unun IP'si, envanterden, aynı yöntemle.

**`docker_project.yml`**

- [ ] **Play 1:** `hosts: _development`. Docker kurulum task'ları bir kez, üç worker'a birden.
- [ ] **Play 2–4:** PostgreSQL → Node.js → React. Her play'de `vars:` ile `container_path`, `container_name`, `image_name`. Task'lar bu değişkenleri kullanır, task adlarında da `{{ container_name }}` geçer.
- [ ] Node.js ve React play'lerinde `copy`'den sonra, build'den önce `template` ile `.env` yazılır.
- [ ] Şifre içeren `.env` sunucuda `0600`, React'in `.env`'si `0644` izniyle.
- [ ] Template `db_password` kullandığı için Node.js play'i de `secret.yml`'i yükler.

### Acceptance Criteria

- [ ] `ansible-playbook docker_project.yml --ask-vault-pass` → bütün host'larda `failed=0`.
- [ ] `ansible _ansible_nodejs -b -m ansible.builtin.command -a "grep -v PASSWORD /home/ec2-user/nodejs/.env"` → ilk satır `# Ansible managed`, `DB_HOST` değeri `ansible-inventory --host ansible_postgresql` çıktısındaki `private_ip_address` ile aynı. (`grep -v PASSWORD`: şifre ekrana basılmıyor.)
- [ ] `ansible _ansible_react -b -m ansible.builtin.command -a "cat /home/ec2-user/react/.env"` → Node.js'in doğru IP'si, `:5000/` ile bitiyor.
- [ ] Tarayıcıda kayıt eklenebiliyor.
- [ ] Bu story boyunca hiçbir dosyaya IP elle yazılmadı.

---

## DEVOPS-207-8 · 3. grup: Rollerle tek playbook ve Galaxy rolü

**Sprint:** Gün 2 · **Story Points:** 5

> DevOps engineer olarak Docker kurulumunu ve her bileşeni başka projelerde de kullanılabilecek rollere ayırmak istiyorum. Playbook sadece "hangi rol hangi grupta" demeli.

### Açıklama

Kodu yeniden yazmıyoruz, **taşıyoruz**. `docker_project.yml`'deki her play'in `tasks:` bölümü bir rolün `tasks/main.yml`'ine, `vars:` bölümü `vars/main.yml`'ine gider. Rol kendi dosyalarını (`files/`, `templates/`) taşır, **sırrı taşımaz**: şifreyi rolü çağıran play verir.

İkinci adımda kendi `docker` rolümüz yerine topluluğun en çok kullandığı Docker rolünü Ansible Galaxy'den alıyoruz.

### Sub-task'lar

**Rol iskeleti**

- [ ] `roles/` altında `ansible-galaxy role init` ile dört rol: `docker`, `postgre`, `nodejs`, `react`.

**Rollerin içi**

- [ ] `docker`: Play 1'in task'ları → `tasks/main.yml`.
- [ ] `postgre`: `files/postgres/` (Dockerfile, `init.sql`), `vars/main.yml` (`container_path`, `container_name`, `image_name`), `tasks/main.yml`.
- [ ] `nodejs` ve `react`: `files/nodejs/` ve `files/react/` (kod + Dockerfile, **`.env` olmadan**), `templates/env.j2` (207-7'deki template'ler), `vars/main.yml`, `tasks/main.yml`.
- [ ] Rol içindeki `copy` ve `template` kaynakları rolün kendi `files/` ve `templates/` klasörlerinden okunur. `{{ playbook_dir }}` kullanılmaz.
- [ ] Hiçbir rolün içinde şifre yok.

**`play-role.yml`**

- [ ] 4 play, her birinde tek rol: `docker` → `_development`, `postgre` → `_ansible_postgresql`, `nodejs` → `_ansible_nodejs`, `react` → `_ansible_react`.
- [ ] Şifreyi kullanan iki play'de (`postgre`, `nodejs`) `vars_files: secret.yml`.
- [ ] `ansible.cfg`'ye `roles_path` eklemek gerekmiyor: playbook'un yanındaki `roles/` kendiliğinden aranır.

**Galaxy rolü**

- [ ] `ansible-galaxy search docker --platform EL --author geerlingguy` ile rolü bul. GitHub sayfasında README'deki "Role Variables" bölümünü oku.
- [ ] `requirements.yml`: `geerlingguy.docker`, **sürümü sabit: `8.0.1`**. Rolün kendisi repoya girmez, sadece bu liste girer.
- [ ] `ansible-galaxy install -r requirements.yml`
- [ ] `play-newrole.yml`: `play-role.yml`'in aynısı, sadece ilk play'de `docker` yerine `geerlingguy.docker`:
  - Rolün `docker_users` varsayılanını play `vars:` ile ez: `ec2-user`.
  - Galaxy rolü `python3-requests`'i kurmuyor. Rolden **önce** çalışan bir task ile kur (`pre_tasks`).

### Acceptance Criteria

- [ ] `ansible-playbook play-role.yml --ask-vault-pass` → `failed=0`. Task adlarının başında rol adı var: `TASK [nodejs : ...]`
- [ ] Docker zaten kurulu olduğu için `docker` rolünün task'ları `ok` dönüyor, `changed` değil.
- [ ] Tarayıcıda kayıt eklenebiliyor, 207-7'de eklenen kayıtlar duruyor.
- [ ] `ansible-galaxy install -r requirements.yml` → `geerlingguy.docker (8.0.1) was installed successfully`
- [ ] `ansible-playbook play-newrole.yml --ask-vault-pass` → `failed=0`
- [ ] `ansible _development -m ansible.builtin.command -a "id ec2-user"` → çıktıda `docker` grubu var.
- [ ] `ansible _development -b -m ansible.builtin.command -a "docker compose version"` çalışıyor.
- [ ] `find roles -name .env` → sonuç yok.

---

## DEVOPS-207-9 · (Opsiyonel) İkinci çalıştırmada `changed=0` ve kalıcı veri

**Sprint:** Gün 2 · **Story Points:** 3 · **Label:** `stretch-goal`

> DevOps engineer olarak hiçbir şey değişmediyse playbook'un hiçbir şeye dokunmamasını istiyorum, çünkü şu an her çalıştırmada container'lar silinip yeniden kuruluyor: kesinti oluyor ve gerçek bir değişikliği gürültüden ayıramıyorum.

### Açıklama

Şu anki "önce sil, sonra kur" kalıbının üç bedeli var:

- `PLAY RECAP` her seferinde bileşen başına `changed=4` gösteriyor.
- Her çalıştırmada birkaç saniyelik kesinti oluyor.
- Silme ile kurma arasında bir hata olursa çalışan hiçbir şey kalmıyor.

Doğru soru "ne zaman yeniden build etmeliyim?" Cevap: dosyalar değiştiğinde. `copy` ve `template` bunu zaten söylüyor (`changed`).

### Sub-task'lar

- [ ] `nodejs` ve `react` rollerinde `copy` ve `template` task'larının sonucunu `register` ile kaydet.
- [ ] İki "Remove" task'ını sil.
- [ ] Build task'ında `force_source`: dosyalardan biri değiştiyse yeniden build et.
- [ ] `postgre` rolünde aynısı (template yok, sadece `copy` sonucu).
- [ ] `docker_container` task'ı aynı kalır: image değişirse container'ı kendisi yeniler.

### Acceptance Criteria

- [ ] `play-role.yml` art arda iki kez çalıştırıldığında ikincide bütün host'lar `changed=0`.
- [ ] `roles/nodejs/templates/env.j2`'nin sonuna `# test` satırı eklenip playbook çalıştırıldığında **sadece** `ansible_nodejs` `changed` (template, build, container), diğerleri `changed=0`. Sonra satırı geri al.
- [ ] Tarayıcıdan bir kayıt ekle → `docker rm -f cw_postgre` ile container'ı elle sil → playbook'u çalıştır → container geri geldi ve kayıt duruyor.

---

## Definition of Done (Epic)

| #  | Gereksinim                                                                     | Story               |
| -- | ------------------------------------------------------------------------------ | ------------------- |
| 1  | 1 control + 3 worker EC2, SG'ler en az yetkiyle                                | 207-1               |
| 2  | PostgreSQL 5432 sadece Node.js'ten · Node.js 5000 · React 3000, 80           | 207-1               |
| 3  | Her şey control node'dan, `ansible.cfg` control'de, dynamic inventory       | 207-2, 207-3        |
| 4  | `todo-app-pern` işin başında GitHub'dan çekilir                          | 207-2               |
| 5  | Docker bütün worker'lara Ansible ile kurulur                                 | 207-5, 207-7, 207-8 |
| 6  | PostgreSQL: dosyalar control'den, image, `init.sql`, şifre vault'ta, volume | 207-4, 207-5        |
| 7  | Node.js: `.env`, `server` klasörü, image, port 5000                      | 207-4, 207-5, 207-7 |
| 8  | React: `.env`, `client` klasörü, image, port 3000                        | 207-4, 207-5, 207-7 |
| 9  | 1. grup: her worker için ayrı playbook                                       | 207-5               |
| 10 | 2. grup: rolsüz tek playbook                                                  | 207-7               |
| 11 | 3. grup: rollerle tek playbook                                                 | 207-8               |

- [ ] Yukarıdaki 11 gereksinim karşılandı.
- [ ] Uygulama tarayıcıdan çalışıyor: kayıt ekleme, düzenleme, silme.
- [ ] Repoda düz metin şifre ve `.env` yok (`git ls-files | grep '\.env$'` → sonuç yok).
- [ ] Son hali GitHub'a push edildi.

## Temizlik (Gün 2 sonu)

Kaynakları herkes kendisi siler. 4 EC2 ücretli ve RHEL lisansı saatlik ücrete dahil, makineleri açık bırakma.

- [ ] **Önce push, sonra destroy.** Kendi bilgisayarında `terraform destroy` → `Destroy complete!`
- [ ] EC2 konsolunda `stack = ansible_project` filtresiyle instance kalmadı.
- [ ] IAM → Roles'da `project-207-control-<adın>` kalmadı.

## Kaynaklar

- [amazon.aws.aws_ec2 inventory plugin](https://docs.ansible.com/ansible/latest/collections/amazon/aws/aws_ec2_inventory.html)
- [Ansible Vault](https://docs.ansible.com/ansible/latest/vault_guide/index.html)
- [community.docker.docker_image](https://docs.ansible.com/ansible/latest/collections/community/docker/docker_image_module.html) · [docker_container](https://docs.ansible.com/ansible/latest/collections/community/docker/docker_container_module.html)
- [Docker Engine on RHEL](https://docs.docker.com/engine/install/rhel/)
- [postgres image: Initialization scripts](https://hub.docker.com/_/postgres)
- [Create React App: environment variables](https://create-react-app.dev/docs/adding-custom-environment-variables/)
- [template modülü](https://docs.ansible.com/ansible/latest/collections/ansible/builtin/template_module.html) · [Special variables (`hostvars`, `groups`)](https://docs.ansible.com/ansible/latest/reference_appendices/special_variables.html)
- [Roles](https://docs.ansible.com/ansible/latest/playbook_guide/playbooks_reuse_roles.html) · [Galaxy: installing roles](https://docs.ansible.com/ansible/latest/galaxy/user_guide.html#installing-roles-from-galaxy) · [geerlingguy.docker](https://github.com/geerlingguy/ansible-role-docker)
