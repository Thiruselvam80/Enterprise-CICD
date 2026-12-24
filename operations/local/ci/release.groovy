import jenkins.model.Jenkins
import org.jenkinsci.plugins.workflow.job.WorkflowJob
import org.jenkinsci.plugins.workflow.cps.CpsFlowDefinition

def j = Jenkins.get()
assert j.useSecurity && j.numExecutors == 0
assert j.getNode('enterprise-lab') != null
def job = j.getItem('lab-release')
if (!job) {
    job = j.createProject(WorkflowJob, 'lab-release')
    job.description = 'Enterprise lab release (managed locally)'
}
assert job instanceof WorkflowJob && job.description == 'Enterprise lab release (managed locally)'
assert !job.isBuilding()
job.definition = new CpsFlowDefinition(new String('PIPELINE_SOURCE'.decodeBase64(), 'UTF-8'), true)
job.save()
println 'Release job ready'
