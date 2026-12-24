import hudson.model.FreeStyleProject
import hudson.model.Node
import hudson.slaves.DumbSlave
import hudson.slaves.JNLPLauncher
import hudson.tasks.Shell
import jenkins.model.Jenkins

def j = Jenkins.get()
assert j.useSecurity && j.securityRealm.allUsers*.id == ['admin']
assert !j.authorizationStrategy.isAllowAnonymousRead()
assert !j.securityRealm.allowsSignup()
assert j.nodes.every { it.nodeName == 'enterprise-lab' }
assert j.items.every { it.name.startsWith('lab-test-') || it.name == 'lab-release' }
j.setNumExecutors(0)
j.save()
def agent = j.getNode('enterprise-lab')
if (agent == null) {
    agent = new DumbSlave('enterprise-lab', '/home/agent', new JNLPLauncher())
    agent.setMode(Node.Mode.EXCLUSIVE)
    agent.setNumExecutors(1)
    j.addNode(agent)
}
['frontend':'web', 'backend-api':'apis', 'payment-service':'services'].each { name, group ->
    def key = "lab-test-${name}"
    if (j.getItem(key) == null) {
        def job = j.createProject(FreeStyleProject, key)
        job.setAssignedLabel(agent.selfLabel)
        job.setDescription("Local unit tests for ${name} (read-only source tree)")
        job.buildersList.add(new Shell("cd /src/${group}/${name}\npython -B -m pytest -q -p no:cacheprovider tests\n"))
        job.save()
    }
}
println 'Lab jobs ready'
