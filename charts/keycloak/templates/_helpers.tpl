{{- define "keycloak.name" -}}
{{- .Release.Name | trunc 50 | trimSuffix "-" -}}
{{- end -}}

{{- define "keycloak.labels" -}}
app.kubernetes.io/name: keycloak
app.kubernetes.io/instance: {{ .Release.Name }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
app.kubernetes.io/part-of: kindcloak
helm.sh/chart: {{ .Chart.Name }}-{{ .Chart.Version }}
{{- end -}}

{{- define "keycloak.selectorLabels" -}}
app.kubernetes.io/name: keycloak
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end -}}

{{- define "keycloak.dbHost" -}}
{{- if eq .Values.database.mode "builtin" -}}
{{ include "keycloak.name" . }}-postgres
{{- else if eq .Values.database.mode "cnpg" -}}
{{ include "keycloak.name" . }}-db-rw
{{- else if eq .Values.database.mode "external" -}}
{{ required "database.external.host is required when database.mode=external" .Values.database.external.host }}
{{- else -}}
{{ fail (printf "unknown database.mode '%s' (builtin | cnpg | external)" .Values.database.mode) }}
{{- end -}}
{{- end -}}

{{- define "keycloak.dbPort" -}}
{{- if eq .Values.database.mode "external" -}}{{ .Values.database.external.port }}{{- else -}}5432{{- end -}}
{{- end -}}

{{/* Name and keys of the Secret that holds the database credentials. */}}
{{- define "keycloak.dbCredentials" -}}
{{- if eq .Values.database.mode "cnpg" -}}
{{ include "keycloak.name" . }}-db-app
{{- else -}}
{{ include "keycloak.name" . }}-credentials
{{- end -}}
{{- end -}}

{{- define "keycloak.dbUsernameKey" -}}
{{- if eq .Values.database.mode "cnpg" -}}username{{- else -}}db-username{{- end -}}
{{- end -}}

{{- define "keycloak.dbPasswordKey" -}}
{{- if eq .Values.database.mode "cnpg" -}}password{{- else -}}db-password{{- end -}}
{{- end -}}

{{/*
The environment variables the chart sets itself, as a YAML list. The Deployment leaves
out those that the values env or extraEnv set as well: a container must not name a
variable twice - server-side apply, the default of Helm 4, refuses such a list.
*/}}
{{- define "keycloak.ownEnv" -}}
- name: POD_IP
  valueFrom:
    fieldRef:
      fieldPath: status.podIP
- name: JAVA_OPTS_APPEND
  value: "-Djgroups.bind.address=$(POD_IP)"
- name: KC_BOOTSTRAP_ADMIN_USERNAME
  valueFrom:
    secretKeyRef:
      name: {{ include "keycloak.name" . }}-credentials
      key: admin-username
- name: KC_BOOTSTRAP_ADMIN_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "keycloak.name" . }}-credentials
      key: admin-password
- name: KC_DB
  value: postgres
- name: KC_DB_URL
  value: "jdbc:postgresql://{{ include "keycloak.dbHost" . }}:{{ include "keycloak.dbPort" . }}/{{ .Values.database.name }}"
- name: KC_DB_USERNAME
  valueFrom:
    secretKeyRef:
      name: {{ include "keycloak.dbCredentials" . }}
      key: {{ include "keycloak.dbUsernameKey" . }}
- name: KC_DB_PASSWORD
  valueFrom:
    secretKeyRef:
      name: {{ include "keycloak.dbCredentials" . }}
      key: {{ include "keycloak.dbPasswordKey" . }}
- name: KC_HTTP_ENABLED
  value: "true"
- name: KC_HEALTH_ENABLED
  value: "true"
- name: KC_METRICS_ENABLED
  value: "true"
# Keep probes and metrics on plain HTTP even when HTTPS is enabled.
- name: KC_HTTP_MANAGEMENT_SCHEME
  value: http
- name: KC_LOG_LEVEL
  value: {{ .Values.logLevel | quote }}
{{- if .Values.hostname }}
- name: KC_HOSTNAME
  value: {{ .Values.hostname | quote }}
- name: KC_HOSTNAME_BACKCHANNEL_DYNAMIC
  value: "true"
{{- else }}
- name: KC_HOSTNAME_STRICT
  value: "false"
{{- end }}
{{- if .Values.proxyHeaders }}
- name: KC_PROXY_HEADERS
  value: {{ .Values.proxyHeaders | quote }}
{{- end }}
{{- if .Values.features }}
- name: KC_FEATURES
  value: {{ .Values.features | quote }}
{{- end }}
{{- if .Values.featuresDisabled }}
- name: KC_FEATURES_DISABLED
  value: {{ .Values.featuresDisabled | quote }}
{{- end }}
{{- if .Values.debug.enabled }}
- name: KC_DEBUG
  value: "true"
- name: KC_DEBUG_PORT
  value: "*:5005"
- name: KC_DEBUG_SUSPEND
  value: {{ if .Values.debug.suspend }}"y"{{ else }}"n"{{ end }}
{{- end }}
{{- if .Values.https.enabled }}
- name: KC_HTTPS_CERTIFICATE_FILE
  value: /etc/keycloak/tls/tls.crt
- name: KC_HTTPS_CERTIFICATE_KEY_FILE
  value: /etc/keycloak/tls/tls.key
{{- if .Values.https.clientAuth }}
- name: KC_HTTPS_CLIENT_AUTH
  value: {{ .Values.https.clientAuth | quote }}
{{- end }}
{{- if .Values.https.truststoreSecretName }}
# The HTTPS listener's own truststore: client certificates are verified
# against this CA only. (KC_TRUSTSTORE_PATHS would add it to the system
# truststore, which also trusts the JDK's public CAs and the cluster CA.)
- name: KC_HTTPS_TRUST_STORE_FILE
  value: /etc/keycloak/truststore/ca.crt
- name: KC_HTTPS_TRUST_STORE_TYPE
  value: PEM
{{- end }}
{{- end }}
{{- if .Values.tracing.enabled }}
- name: KC_TRACING_ENABLED
  value: "true"
- name: KC_TRACING_ENDPOINT
  value: {{ required "tracing.endpoint is required when tracing.enabled=true" .Values.tracing.endpoint | quote }}
{{- end }}
{{- end -}}
