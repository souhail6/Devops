#!/bin/bash
# Ateliers 2 à 5 : plugins, Tools, serveur SonarQube et jobs Jenkins.
# A lancer quand setup.sh est terminé : sudo bash jenkins-config.sh
set -euo pipefail
HOME_J=/var/lib/jenkins
GROOVY=$HOME_J/init.groovy.d/ateliers.groovy
LOG=$HOME_J/ateliers-config.log
URL=http://localhost:8080/login

if pgrep -f '[/]setup.sh' >/dev/null; then
  echo "setup.sh n'est pas terminé. Attendre, puis relancer."; exit 1
fi

echo "=== Plugins : Blue Ocean, SonarQube Scanner ==="
JAR=/opt/jenkins-plugin-manager.jar
[ -s "$JAR" ] || { curl -fL -o "$JAR.tmp" https://github.com/jenkinsci/plugin-installation-manager-tool/releases/download/2.14.0/jenkins-plugin-manager-2.14.0.jar; mv "$JAR.tmp" "$JAR"; }
WAR=$(find /usr/share/java /usr/share/jenkins -name jenkins.war 2>/dev/null | head -1)
[ -n "$WAR" ] || { echo "jenkins.war introuvable"; exit 1; }
systemctl stop jenkins
# Jenkins repart même si une étape échoue
trap 'rm -f "$GROOVY"; systemctl start jenkins' EXIT
java -jar "$JAR" --war "$WAR" --plugin-download-directory $HOME_J/plugins \
  --plugins blueocean sonar workflow-aggregator git junit timestamper credentials-binding

mkdir -p $HOME_J/init.groovy.d
cat > "$GROOVY" <<'G'
import jenkins.model.Jenkins
import hudson.model.JDK
import hudson.tasks.Maven

def j   = Jenkins.get()
def log = new File(j.rootDir, 'ateliers-config.log')
log.text = ''
def etape = { String nom, Closure c ->
    try { c(); log << "OK      ${nom}\n" }
    catch (Throwable t) { log << "ERREUR  ${nom} : ${t}\n" }
}
def classe = { String n -> j.pluginManager.uberClassLoader.loadClass(n) }

etape('Tools > JDK JAVA_HOME') {
    def d = j.getDescriptorByType(JDK.DescriptorImpl)
    d.setInstallations(new JDK('JAVA_HOME', '/usr/lib/jvm/java-21-openjdk-amd64/'))
    d.save()
}
etape('Tools > Maven M2_HOME') {
    def d = j.getDescriptorByType(Maven.DescriptorImpl)
    d.setInstallations(new Maven.MavenInstallation('M2_HOME', '/usr/share/maven', []))
    d.save()
}
etape('System > serveur SonarQube') {
    def cfg  = j.getExtensionList(classe('hudson.plugins.sonar.SonarGlobalConfiguration'))[0]
    def trig = classe('hudson.plugins.sonar.model.TriggersConfig').getDeclaredConstructor().newInstance()
    def ctor = classe('hudson.plugins.sonar.SonarInstallation').constructors.find { it.parameterCount == 9 }
    def inst = ctor.newInstance(['SonarQube', 'http://192.168.33.10:9000', 'sonar-token',
                                 null, null, null, null, null, trig] as Object[])
    def tab = java.lang.reflect.Array.newInstance(inst.getClass(), 1)
    tab[0] = inst
    cfg.setInstallations(tab)
    cfg.setBuildWrapperEnabled(true)
    cfg.save()
}

def creer = { String nom, String xml ->
    etape("Job ${nom}") {
        if (j.getItem(nom) == null) {
            j.createProjectFromXML(nom, new ByteArrayInputStream(xml.getBytes('UTF-8')))
        }
    }
}
def pipeline = { String script -> """<flow-definition>
  <definition class="org.jenkinsci.plugins.workflow.cps.CpsScmFlowDefinition">
    <scm class="hudson.plugins.git.GitSCM">
      <configVersion>2</configVersion>
      <userRemoteConfigs><hudson.plugins.git.UserRemoteConfig>
        <url>https://github.com/souhail6/Devops.git</url>
      </hudson.plugins.git.UserRemoteConfig></userRemoteConfigs>
      <branches><hudson.plugins.git.BranchSpec><name>*/main</name></hudson.plugins.git.BranchSpec></branches>
    </scm>
    <scriptPath>${script}</scriptPath>
    <lightweight>true</lightweight>
  </definition>
</flow-definition>""" }

creer('MonPremierJob', '''<project>
  <authToken>souhail</authToken>
  <builders><hudson.tasks.Shell><command>echo "========================================"
echo "Bonjour depuis Jenkins !"
echo "Date systeme : $(date)"
echo "Numero de build : $BUILD_NUMBER"
echo "Nom du job : $JOB_NAME"
echo "Workspace : $WORKSPACE"
echo "========================================"</command></hudson.tasks.Shell></builders>
</project>''')
creer('MonPipelineBlueOcean', pipeline('ateliers/atelier4-blueocean/Jenkinsfile'))
creer('Pipeline-SonarQube',   pipeline('Jenkinsfile-sonarqube'))
creer('Devops-CI',            pipeline('Jenkinsfile'))
log << 'FIN\n'
G
rm -f "$LOG"
chown -R jenkins:jenkins $HOME_J/init.groovy.d $HOME_J/plugins

echo "=== Redémarrage de Jenkins ==="
systemctl start jenkins
for _ in $(seq 90); do
  if grep -q '^FIN' "$LOG" 2>/dev/null && curl -fs -o /dev/null $URL; then break; fi
  sleep 3
done
echo; echo "=== Résultat ==="
cat "$LOG" 2>/dev/null || echo "Pas de résultat. Voir : sudo journalctl -u jenkins -n 40 --no-pager"
trap - EXIT
rm -f "$GROOVY"   # configuration faite une seule fois
