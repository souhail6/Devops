#!/bin/bash
# Credentials Jenkins + serveur SonarQube + lancement de Devops-CI.
# Les tokens sont tapés ici, transmis à Jenkins, puis le fichier temporaire est effacé.
set -uo pipefail
J=/var/lib/jenkins; G=$J/init.groovy.d/secrets.groovy; S=$J/.saisie; LOG=$J/secrets-config.log

U=http://localhost:9000
secret() { local v; read -rsp "$1 : " v; echo >&2; printf '%s' "$v" | tr -d '\r\n'; }
api() { # api <mot de passe> <chemin> [options curl] : le mot de passe ne passe pas en argument
  local p=${1//\\/\\\\}; p=${p//\"/\\\"}; local c=$2; shift 2
  printf 'user = "admin:%s"\n' "$p" | curl -s -K - "$@" "$U/api/$c"
}

echo "=== SonarQube ==="
docker start sonarqube >/dev/null
for _ in $(seq 100); do curl -s $U/api/system/status | grep -q '"status":"UP"' && break; echo -n .; sleep 3; done; echo
echo "Quand on tape un mot de passe, rien ne s'affiche : c'est normal."
for essai in 1 2 3; do
  SP=$(secret "Mot de passe SonarQube de l'utilisateur admin")
  api "$SP" authentication/validate | grep -q '"valid":true' && break
  echo "Mot de passe refusé."; [ $essai = 3 ] && exit 1
done
api "$SP" settings/set --data-urlencode key=sonar.validateWebhooks.allowedAddresses --data-urlencode values=192.168.33.10
if api "$SP" webhooks/list | grep -q '192.168.33.10:8080/sonarqube-webhook'; then W="déjà créé"; else
  W=$(api "$SP" webhooks/create --data-urlencode name=jenkins --data-urlencode url=http://192.168.33.10:8080/sonarqube-webhook/)
  case "$W" in *'"key"'*) W="créé" ;; *) W="ERREUR $W" ;; esac
fi
echo "Webhook : $W"
SONAR=$(api "$SP" user_tokens/generate --data-urlencode "name=jenkins-$(date +%s)" --data-urlencode type=GLOBAL_ANALYSIS_TOKEN \
        | sed -n 's/.*"token":"\([^"]*\)".*/\1/p')
unset SP
[ -n "$SONAR" ] && T="créé" || T="ERREUR"
echo "Token SonarQube : $T"

echo; echo "=== Docker Hub (Entrée vide pour passer) ==="
GH=; DH=
read -rp "Nom d'utilisateur Docker Hub : " DU
DU=$(printf '%s' "$DU" | tr -d '[:space:]' | tr 'A-Z' 'a-z')
if [ -n "$DU" ]; then
  for essai in 1 2 3; do
    DH=$(secret "Mot de passe (ou token) Docker Hub")
    if printf '%s' "$DH" | docker login -u "$DU" --password-stdin >/dev/null 2>&1; then docker logout >/dev/null; echo "Docker Hub : OK"; break; fi
    echo "Refusé."; DH=
  done
fi

echo; echo "=== Dépendances Maven et images Docker (long la première fois) ==="
B=/var/lib/jenkins/workspace/Devops-CI/backend; MVN=ERREUR
base='-Djava.net.preferIPv4Stack=true -Dmaven.wagon.http.retryHandler.count=5'
rc() { echo "MAVEN_OPTS=\"\$MAVEN_OPTS $1\"" | sudo tee /etc/mavenrc >/dev/null; }
rc "$base"
: > ~/maven.log
for essai in $(seq 10); do
  # Après 2 échecs, forcer TLS 1.2 : certaines connexions coupent TLS 1.3
  [ $essai = 3 ] && rc "$base -Djdk.tls.client.protocols=TLSv1.2"
  echo "Maven, tentative $essai/10..."
  if sudo -u jenkins -H bash -c "cd $B && mvn -B -ntp -U clean package && mvn -B -ntp sonar:help" >> ~/maven.log 2>&1; then MVN="OK (tentative $essai)"; break; fi
  grep '\[ERROR\]' ~/maven.log | tail -n 40 | grep -v 'Help' | head -n 2 | cut -c1-250
  # Une vraie erreur de code ou de test ne se répare pas en réessayant
  tail -n 80 ~/maven.log | grep -qE 'COMPILATION ERROR|There are test failures' && { MVN="ERREUR compilation/tests"; break; }
  sleep 5
done
echo "Maven : $MVN"
IMG=OK
for i in mysql:8.0 eclipse-temurin:21-jre-alpine node:24-alpine nginx:alpine; do
  for essai in 1 2 3 4 5; do docker pull -q $i && continue 2; sleep 5; done
  IMG="ERREUR $i"
done
echo "Images : $IMG"

nettoyer() { sudo rm -f "$S" "$G"; }
trap nettoyer EXIT
sudo install -o jenkins -g jenkins -m 600 /dev/null "$S"
printf '%s\n%s\n%s\n%s\n' "$SONAR" "$GH" "$DU" "$DH" | sudo tee "$S" >/dev/null
sudo mkdir -p $J/init.groovy.d
sudo tee "$G" >/dev/null <<'GROOVY'
import jenkins.model.Jenkins
import hudson.util.Secret
import com.cloudbees.plugins.credentials.CredentialsScope
import com.cloudbees.plugins.credentials.SystemCredentialsProvider
import com.cloudbees.plugins.credentials.domains.Domain
import com.cloudbees.plugins.credentials.impl.UsernamePasswordCredentialsImpl
import org.jenkinsci.plugins.plaincredentials.impl.StringCredentialsImpl

def j   = Jenkins.get()
def log = new File(j.rootDir, 'secrets-config.log')
log.text = ''
def etape = { String nom, Closure c ->
    try { c(); log << "OK      ${nom}\n" }
    catch (Throwable t) { log << "ERREUR  ${nom} : ${t.class.simpleName} ${t.message}\n" }
}
def saisie = new File(j.rootDir, '.saisie')
def v = saisie.readLines(); while (v.size() < 4) { v << '' }
saisie.delete()

def ajouter = { cred ->
    def p = SystemCredentialsProvider.getInstance()
    def store = p.getStore()
    def ancien = p.getCredentials().find { it.id == cred.id }
    if (ancien != null) { store.updateCredentials(Domain.global(), ancien, cred) }
    else { store.addCredentials(Domain.global(), cred) }
}
if (v[0]) etape('Credential sonar-token') {
    ajouter(new StringCredentialsImpl(CredentialsScope.GLOBAL, 'sonar-token', 'Token SonarQube', Secret.fromString(v[0])))
}
if (v[1]) etape('Credential github-credentials') {
    ajouter(new UsernamePasswordCredentialsImpl(CredentialsScope.GLOBAL, 'github-credentials', 'GitHub', 'souhail6', v[1]))
}
if (v[2] && v[3]) etape('Credential dockerhub-credentials') {
    ajouter(new UsernamePasswordCredentialsImpl(CredentialsScope.GLOBAL, 'dockerhub-credentials', 'Docker Hub', v[2], v[3]))
}
etape('Serveur SonarQube') {
    def cl   = j.pluginManager.uberClassLoader
    def cfg  = j.getExtensionList(cl.loadClass('hudson.plugins.sonar.SonarGlobalConfiguration'))[0]
    def type = cl.loadClass('hudson.plugins.sonar.SonarInstallation')
    def ctor = type.getConstructors().toList().sort { -it.getParameterTypes().length }[0]
    def types = ctor.getParameterTypes().toList()
    log << "        (constructeur : ${types*.simpleName})\n"
    def textes = ['SonarQube', 'http://192.168.33.10:9000', 'sonar-token']
    def params = types.withIndex().collect { t, i ->
        if (i < 3) return textes[i]
        if (t.simpleName == 'TriggersConfig') return t.getDeclaredConstructor().newInstance()
        if (t == boolean.class) return false
        return null
    }
    def inst = ctor.newInstance(params as Object[])
    def tab = java.lang.reflect.Array.newInstance(type, 1)
    tab[0] = inst
    cfg.setInstallations(tab)
    cfg.setBuildWrapperEnabled(true)
    cfg.save()
}
etape('Lancement de Devops-CI') {
    if (!j.getItem('Devops-CI').scheduleBuild2(45)) { throw new Exception('refusé') }
}
log << 'FIN\n'
GROOVY
sudo chown -R jenkins:jenkins $J/init.groovy.d
sudo rm -f "$LOG"
echo "Redémarrage de Jenkins (quelques minutes)..."
sudo systemctl restart jenkins
for _ in $(seq 120); do
  sudo grep -q '^FIN' "$LOG" 2>/dev/null && curl -fs -o /dev/null http://localhost:8080/login && break
  sleep 3
done
nettoyer
{ echo "=== Résultat ==="
  sudo cat "$LOG" 2>/dev/null || sudo journalctl -u jenkins -n 30 --no-pager
  echo "Maven : $MVN"; echo "Images : $IMG"; cat /etc/mavenrc
  case "$MVN" in ERREUR*) grep -vE '^Download' ~/maven.log | tail -n 60 ;; esac
  echo "Webhook : $W"; echo "Token SonarQube : $T"; [ -n "$DH" ] && echo "Docker Hub : OK" || echo "Docker Hub : absent"
  echo "SonarQube : $(curl -s http://localhost:9000/api/system/status)"
  echo "=== TERMINE ==="; } | tee ~/secrets.log
