const express = require('express');
const path = require('path');

const app = express();
const PORT = process.env.PORT || 4000;

app.set('view engine', 'ejs');
app.set('views', path.join(__dirname, 'views'));

app.use(express.static(path.join(__dirname, 'public')));

const navigation = [
  { name: 'Features', href: '/features' },
  { name: 'Pricing', href: '/pricing' },
  { name: 'Enterprise', href: '/enterprise' },
  { name: 'Store', href: '/store' },
  { name: 'Contact', href: '/contact' }
];

app.use((req, res, next) => {
  res.locals.navigation = navigation;
  res.locals.currentPath = req.path;
  res.locals.year = new Date().getFullYear();
  res.locals.meta = {
    title: 'SoraEdu - Learning in the Cloud',
    description:
      'SoraEdu reimagines hands-on computing and AI education for schools, clubs, and families. Create, experiment, and present—all within the browser, instantly and safely.'
  };
  next();
});

app.get('/', (req, res) => {
  res.render('home', {
    heroCTA: '/features'
  });
});

app.get('/features', (req, res) => {
  res.render('features');
});

app.get('/pricing', (req, res) => {
  res.render('pricing');
});

app.get('/enterprise', (req, res) => {
  res.render('enterprise');
});

app.get('/store', (req, res) => {
  res.render('store');
});

app.get('/contact', (req, res) => {
  res.render('contact');
});

app.get('/demo', (req, res) => {
  res.render('demo');
});

app.get('/login', (req, res) => {
  res.render('login');
});

app.use((req, res) => {
  res.status(404).render('404');
});

app.listen(PORT, () => {
  console.log(`SoraEdu product site is running at http://localhost:${PORT}`);
});
