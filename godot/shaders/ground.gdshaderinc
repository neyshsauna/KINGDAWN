// Kahle Erdstellen, gleiche Formel für Boden (terrain) und Halme (lawn). n/bq = Rauschen, l = Abstand zur Weltmitte
float bare_soil(float n, float bq, float l){
	float big=smoothstep(0.765,0.84,n+(bq-0.5)*0.24);      // seltene größere Stellen mit ausgefranstem Rand
	float small=smoothstep(0.80,0.87,bq)*0.85;              // kleine ausgetretene Flecken
	return max(big,small)*smoothstep(16.0,24.0,l);
}
