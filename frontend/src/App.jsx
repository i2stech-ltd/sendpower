import React, { useState, useEffect } from 'react';
import axios from 'axios';
import Papa from 'papaparse';
import './App.css';

function App() {
  const [senderName, setSenderName] = useState('');
  const [replyTo, setReplyTo] = useState('');
  const [subject, setSubject] = useState('');
  const [recipientsFile, setRecipientsFile] = useState(null);
  const [emailBody, setEmailBody] = useState('');
  const [status, setStatus] = useState('Idle');
  const [log, setLog] = useState('No logs yet. Click "View Latest Errors" to fetch.');
  const [variables, setVariables] = useState([]);

  useEffect(() => {
    if (recipientsFile) {
      Papa.parse(recipientsFile, {
        header: true,
        complete: (results) => {
          const headerVariables = results.meta.fields || [];
          setVariables(['date', 'time', ...headerVariables]);
        }
      });
    }
  }, [recipientsFile]);

  const handleFileChange = (e) => {
    setRecipientsFile(e.target.files[0]);
  };

  const handleSubmit = () => {
    if (!recipientsFile || !emailBody || !senderName || !replyTo || !subject) {
      setStatus('Error: All fields are required.');
      return;
    }

    const formData = new FormData();
    formData.append('sender_name', senderName);
    formData.append('reply_to', replyTo);
    formData.append('subject', subject);
    formData.append('recipients', recipientsFile);
    formData.append('body', emailBody);

    setStatus('Sending...');

    axios.post('http://localhost:8001/send', formData, {
      headers: {
        'Content-Type': 'multipart/form-data',
      },
    })
      .then(response => {
        setStatus(`Success: ${response.data.status}`);
      })
      .catch(error => {
        setStatus(`Error: ${error.message}`);
      });
  };

  const handleViewLogs = () => {
    setLog('Fetching logs...');
    axios.get('http://localhost:8001/log')
      .then(response => {
        setLog(response.data.log || 'No error log found.');
      })
      .catch(error => {
        setLog(`Error fetching logs: ${error.message}`);
      });
  };

  return (
    <div className="App">
      <div className="main-container">
        <div className="form-column">
          <div className="card">
            <h2>Campaign Details</h2>
            <input type="text" placeholder="Sender Name" value={senderName} onChange={e => setSenderName(e.target.value)} />
            <input type="email" placeholder="Reply-To Email" value={replyTo} onChange={e => setReplyTo(e.target.value)} />
            <input type="text" placeholder="Email Subject" value={subject} onChange={e => setSubject(e.target.value)} />
          </div>
          <div className="card">
            <h2>Email Content</h2>
            <textarea placeholder="Email Body (HTML is supported)" value={emailBody} onChange={e => setEmailBody(e.target.value)} />
          </div>
          <div className="card">
            <h2>Recipients</h2>
            <label htmlFor="file-upload" className="custom-file-upload">
              {recipientsFile ? recipientsFile.name : 'Upload recipients.csv'}
            </label>
            <input id="file-upload" type="file" accept=".csv" onChange={handleFileChange} />
          </div>
          <button className="launch-button" onClick={handleSubmit} disabled={status === 'Sending...'}>
            {status === 'Sending...' ? 'Sending...' : 'Launch Campaign'}
          </button>
        </div>
        <div className="status-column">
          <div className="card">
            <h2>Available Variables</h2>
            <div className="variables-list">
              {variables.map(v => <span key={v} className="variable-tag">{{v}}</span>)}
            </div>
          </div>
          <div className="card">
            <h2>Status</h2>
            <p className={`status-message ${status.startsWith('Error') ? 'error' : ''}`}>{status}</p>
          </div>
          <div className="card">
            <h2>Logs</h2>
            <button className="log-button" onClick={handleViewLogs}>View Latest Errors</button>
            <pre className="log-box">{log}</pre>
          </div>
        </div>
      </div>
    </div>
  );
}

export default App;